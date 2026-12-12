import AVFoundation
import BakeryScene
import Foundation
import TinyShiftCore

/// Settings are independent of the existing system completion notification.
struct SoundMix: Equatable {
  var music = true
  var effects = true
  // nil follows the current scene. Only music assets are valid preferences.
  private var preferredTrack: BakerySound?
  var track: BakerySound? {
    get { preferredTrack }
    set { preferredTrack = newValue?.channel == .music ? newValue : nil }
  }
  private var audibleVolume = Soundtrack.defaultVolume
  private var muted = false
  var volume: Double {
    get { muted ? 0 : audibleVolume }
    set {
      muted = newValue <= 0
      if !muted { audibleVolume = min(1, newValue) }
    }
  }
  mutating func toggleMute() { muted.toggle() }

  init() {}
  init(defaults: UserDefaults) {
    music = defaults.object(forKey: "shop.music") as? Bool ?? true
    effects = defaults.object(forKey: "shop.effects") as? Bool ?? true
    track = defaults.string(forKey: "shop.track").flatMap(BakerySound.init(rawValue:))
    volume = defaults.object(forKey: "shop.volume") as? Double ?? Soundtrack.defaultVolume
    muted = muted || defaults.bool(forKey: "shop.muted")
  }

  func save(in defaults: UserDefaults) {
    defaults.set(music, forKey: "shop.music")
    defaults.set(effects, forKey: "shop.effects")
    defaults.set(track?.rawValue, forKey: "shop.track")
    defaults.set(audibleVolume, forKey: "shop.volume")
    defaults.set(muted, forKey: "shop.muted")
  }

  var silent: Bool { volume <= 0 || !(music || effects) }
  func gain(_ channel: SoundChannel) -> Float {
    let main = Float(volume) * channel.relativeGain
    switch channel {
    case .music: return music ? main : 0
    case .effects: return effects ? main : 0
    }
  }
}

@MainActor protocol SoundOutput: AnyObject {
  func play(_ sound: BakerySound, from seconds: Double, gain: Float)
  func fade(_ channel: SoundChannel, to gain: Float, duration: Double)
  func stop(_ channel: SoundChannel)
}

/// Keep one loop and briefly retain the outgoing player during a song change.
/// A second switch cuts the previous fade short instead of accumulating players.
@MainActor final class DeviceAudio: SoundOutput {
  private var players: [BakerySound: AVAudioPlayer] = [:]
  private var outgoing: AVAudioPlayer?
  private var retiring: Task<Void, Never>?

  func play(_ sound: BakerySound, from seconds: Double, gain: Float) {
    let music = sound.channel == .music
    if players[sound] == nil, let url = SoundLibrary.url(for: sound) {
      players[sound] = try? AVAudioPlayer(contentsOf: url)
    }
    guard let player = players[sound], player.duration > 0 else { return }
    player.numberOfLoops = music ? -1 : 0
    player.currentTime = max(0, seconds).truncatingRemainder(dividingBy: player.duration)
    player.volume = music ? 0 : gain
    if player.play(), music {
      if let previous = players.keys.first(where: { $0.channel == .music && $0 != sound }) {
        clearOutgoing()
        outgoing = players.removeValue(forKey: previous)
        outgoing?.setVolume(0, fadeDuration: 0.24)
        retiring = Task { [weak self] in
          do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
          self?.clearOutgoing()
        }
      }
      player.setVolume(gain, fadeDuration: Soundtrack.fadeIn)
    }
  }

  private func clearOutgoing() {
    retiring?.cancel()
    retiring = nil
    outgoing?.stop()
    outgoing = nil
  }

  func fade(_ channel: SoundChannel, to gain: Float, duration: Double) {
    for (cue, player) in players where cue.channel == channel && player.isPlaying {
      player.setVolume(gain, fadeDuration: duration)
    }
  }
  func stop(_ channel: SoundChannel) {
    if channel == .music { clearOutgoing() }
    for (cue, player) in players where cue.channel == channel {
      player.stop()
      if channel == .music { players.removeValue(forKey: cue) }
    }
  }
}

/// At most one non-repeating timer, shared by all enabled tracks. Background
/// drawing, paused scenes and frame-rate changes never drive audio.
@MainActor final class ShopAudio {
  private struct Playback {
    let score: Soundtrack
    let end: Double
    let clock: () -> Double
  }
  private var playback: Playback?
  private let output: SoundOutput?
  private var mix: SoundMix
  private var timer: Timer?
  private var next = 0
  private var fading = false
  private let fadeLength = Soundtrack.fadeOut
  var isPlaying: Bool { playback != nil }
  var nextWake: Date? { timer?.fireDate }

  init(output: SoundOutput?, mix: SoundMix) {
    self.output = output
    self.mix = mix
  }

  func play(market: Market, plan: MarketPlan?, until end: Double, clock: @escaping () -> Double) {
    guard output != nil else { return }
    playback = Playback(score: Soundtrack(market: market, plan: plan), end: end, clock: clock)
    synchronize()
  }

  /// Refresh the next few orders without touching the looping music player.
  func restock(market: Market, plan: MarketPlan) {
    guard let run = playback, run.end == .infinity else { return }
    let score = Soundtrack(market: market, plan: plan)
    playback = Playback(score: score, end: run.end, clock: run.clock)
    let now = run.clock()
    next = score.cues.firstIndex { $0.at > now } ?? score.cues.count
    advance()
  }

  /// Start, resume or wake at the actual music position. Never fire old effects
  /// after seeking past them, even if sleep crossed several orders.
  func synchronize() {
    guard let run = playback else { return }
    let now = run.clock()
    guard now < run.end else {
      stop()
      return
    }
    next = run.score.cues.firstIndex { $0.at > now } ?? run.score.cues.count
    for channel in SoundChannel.allCases { output?.stop(channel) }
    fading = false
    if mix.gain(.music) > 0 {
      output?.play(mix.track ?? run.score.music, from: now, gain: mix.gain(.music))
    }
    advance()
  }

  func setMix(_ updated: SoundMix) {
    let previous = mix
    mix = updated
    guard let run = playback, previous != updated else { return }
    let now = run.clock()
    guard now < run.end else {
      stop()
      return
    }
    let track = mix.track ?? run.score.music
    let switched = track != (previous.track ?? run.score.music)
    for channel in SoundChannel.allCases {
      let gain = mix.gain(channel)
      let old = previous.gain(channel)
      let changeSong = channel == .music && switched && gain > 0
      guard gain != old || changeSong else { continue }
      if gain == 0 {
        output?.stop(channel)
      } else if channel == .music && (old == 0 || changeSong) {
        fading = false
        output?.play(track, from: now, gain: gain)
      } else if channel != .music || !fading {
        output?.fade(channel, to: gain, duration: 0.045)
      }
    }
    // Reconsider future cues that were disabled when the previous timer was set.
    // A live volume adjustment must not drop an imminent enabled cue.
    if SoundChannel.allCases.contains(where: { previous.gain($0) == 0 && mix.gain($0) > 0 }) {
      next = run.score.cues.firstIndex { $0.at > now } ?? run.score.cues.count
    }
    advance()
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    guard playback != nil else { return }
    playback = nil
    for channel in SoundChannel.allCases { output?.stop(channel) }
  }

  func advance() {
    timer?.invalidate()
    timer = nil
    guard let run = playback else { return }
    let now = run.clock()
    guard now < run.end else {
      stop()
      return
    }
    guard !mix.silent else { return }
    var due: Double?
    while next < run.score.cues.count {
      let cue = run.score.cues[next]
      guard cue.at < run.end else { break }
      let gain = mix.gain(cue.sound.channel)
      if gain > 0 {
        if cue.at > now {
          due = cue.at
          break
        }
        if now - cue.at < 0.16 { output?.play(cue.sound, from: 0, gain: gain) }
      }
      next += 1
    }
    if run.end.isFinite, mix.gain(.music) > 0, !fading {
      if run.end - now <= fadeLength {
        output?.fade(.music, to: 0, duration: run.end - now)
        fading = true
      } else {
        due = min(due ?? run.end, run.end - fadeLength)
      }
    }
    guard let due else { return }
    let fire = Date().addingTimeInterval(max(0.002, due - run.clock()))
    let pending = Timer(fire: fire, interval: 0, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.advance() }
    }
    pending.tolerance = 0.009
    RunLoop.main.add(pending, forMode: .common)
    timer = pending
  }
}
