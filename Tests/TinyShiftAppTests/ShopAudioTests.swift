import AVFoundation
import BakeryScene
import TinyShiftCore
import XCTest

@testable import TinyShift

final class ShopAudioTests: XCTestCase {
  @MainActor final class Output: SoundOutput {
    var events: [BakerySound] = []
    var lastStart: Double?
    var lastVolume: [SoundChannel: Float] = [:]
    var stopped: Set<SoundChannel> = []
    var time: Double = 0
    func play(_ sound: BakerySound, from seconds: Double, gain: Float) {
      stopped.remove(sound.channel)
      events.append(sound)
      if sound.channel == .music { lastStart = seconds }
      lastVolume[sound.channel] = gain
    }
    func fade(_ channel: SoundChannel, to gain: Float, duration: Double) {
      lastVolume[channel] = gain
    }
    func stop(_ channel: SoundChannel) { stopped.insert(channel) }
  }

  @MainActor func testMirrorsTheClockAndSkipsUnheardCuesOnSeek() async throws {
    let output = Output()
    let audio = ShopAudio(output: output, mix: SoundMix())
    defer { audio.stop() }
    let trial = TrialClip(market: .spring, section: .minute, guest: .duck)
    audio.play(market: .spring, plan: trial.plan, until: trial.length) { output.time }
    XCTAssertEqual(output.events, [.sugarSnow])
    XCTAssertNotNil(audio.nextWake)
    output.time = 0.70
    audio.advance()
    audio.advance()
    XCTAssertEqual(output.events, [.sugarSnow])
    output.time = 49.88
    audio.synchronize()
    XCTAssertEqual(output.events, [.sugarSnow, .sugarSnow])
    XCTAssertEqual(output.lastStart, 49.88)
    output.time = 50.07
    audio.advance()
    XCTAssertEqual(output.events.last, .sugarSnow)
    output.time = 53.01
    audio.advance()
    audio.advance()
    XCTAssertEqual(output.events.suffix(2), [.sugarSnow, .tongs])
    output.time = 56.82
    audio.advance()
    XCTAssertEqual(output.events.suffix(2), [.tongs, .paper])
    output.time = 57
    audio.stop()
    XCTAssertNil(audio.nextWake)
    XCTAssertFalse(audio.isPlaying)
    XCTAssertEqual(output.stopped, Set(SoundChannel.allCases))
    output.time = 59.18
    audio.advance()
    XCTAssertFalse(output.events.contains(.handOver))
  }

  @MainActor func testChangingChannelsDoesNotRestartMusicOrReplayOldEffects() async {
    let output = Output()
    var mix = SoundMix()
    mix.music = false
    mix.effects = false
    let audio = ShopAudio(output: output, mix: mix)
    defer { audio.stop() }
    let plan = MarketPlan(minutes: 1, seed: 71)
    audio.play(market: .evening, plan: plan, until: 60) { output.time }
    XCTAssertNil(audio.nextWake)
    XCTAssertTrue(output.events.isEmpty)
    output.time = 20
    mix.music = true
    audio.setMix(mix)
    XCTAssertEqual(output.events, [.lamplight])
    XCTAssertEqual(output.lastStart, 20)
    output.time = 52.3
    mix.effects = true
    audio.setMix(mix)
    output.time = 52.96
    audio.advance()
    mix.volume = 0.5
    audio.setMix(mix)
    XCTAssertEqual(output.events, [.lamplight, .tongs])
    XCTAssertEqual(output.lastVolume[.effects], 0.5)
    mix.effects = false
    audio.setMix(mix)
    XCTAssertTrue(output.stopped.contains(.effects))
    output.time = 54.05
    audio.advance()
    mix.effects = true
    audio.setMix(mix)
    XCTAssertEqual(output.events, [.lamplight, .tongs])
    output.time = 58.62
    audio.advance()
    XCTAssertEqual(output.events, [.lamplight, .tongs])
    output.time = 58.68
    audio.advance()
    XCTAssertEqual(output.lastVolume[.music], 0)
    output.time = 59.18
    audio.advance()
    XCTAssertEqual(output.events.last, .handOver)
    mix.volume = 0
    audio.setMix(mix)
    XCTAssertEqual(output.stopped, Set(SoundChannel.allCases))
    XCTAssertNil(audio.nextWake)
    output.time = 80
    audio.synchronize()
    XCTAssertFalse(audio.isPlaying)
  }

  @MainActor func testPersistentSwitchesLeaveTheCompletionAlertAndFrameRateIndependent()
    async throws
  {
    let name = "TinyShift.SoundTest.\(UUID())"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let model = Model(defaults: defaults, store: nil, allowSystemAlerts: false)
    XCTAssertEqual(model.mix, SoundMix())
    model.mix.music = false
    model.mix.volume = 0.6
    XCTAssertTrue(model.sound)
    let again = Model(defaults: defaults, store: nil, allowSystemAlerts: false)
    XCTAssertEqual(again.mix, model.mix)
    XCTAssertTrue(again.mix.effects)
    again.pace = .economy
    again.sound = false
    again.mix.effects = false
    XCTAssertTrue(again.mix.silent)
    again.mix.music = true
    XCTAssertFalse(again.sound)
    XCTAssertEqual(again.pace, .economy)
    XCTAssertFalse(again.mix.silent)
    again.mix.toggleMute()
    var persisted = SoundMix(defaults: defaults)
    XCTAssertTrue(persisted.silent)
    persisted.toggleMute()
    XCTAssertEqual(persisted.volume, 0.6)
    XCTAssertTrue(persisted.music)
    XCTAssertFalse(persisted.effects)
  }

  @MainActor func testModelStopsMusicDuringConfirmationAndAtDeadline() async throws {
    let name = "TinyShift.AudioSessionTest.\(UUID())"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let output = Output()
    let clock = SessionClock {
      MainActor.assumeIsolated { Date(timeIntervalSinceReferenceDate: 800_000_000 + output.time) }
    }
    let model = Model(
      defaults: defaults, store: nil, allowSystemAlerts: false, clock: clock, soundOutput: output)
    model.sound = false
    model.focusMinutes = 1
    model.start(.focus)
    XCTAssertEqual(output.events, [.sugarSnow])
    output.time = 12
    model.askToStop()
    XCTAssertFalse(model.audio.isPlaying)
    output.time = 42
    model.cancelStop()
    XCTAssertEqual(output.lastStart, 12)
    model.pace = .economy
    model.pace = .normal
    XCTAssertEqual(output.events, [.sugarSnow, .sugarSnow])
    output.time = 90
    model.tick()
    XCTAssertFalse(model.audio.isPlaying)
    XCTAssertNil(model.audio.nextWake)
    XCTAssertTrue(model.records.isEmpty)
    XCTAssertEqual(model.sold, 1)
    model.confirmCompletion()
    XCTAssertEqual(model.records.count, 1)
    model.focusMinutes = 40
    model.market = .evening
    model.start(.rest)
    XCTAssertEqual(output.events.last, .lamplight)
    output.time += 53
    model.audio.advance()
    XCTAssertEqual(output.events.last, .lamplight)
    model.askToStop()
    model.endEarly()
    XCTAssertFalse(model.audio.isPlaying)
    XCTAssertEqual(model.records.count, 1)
  }

  @MainActor func testExtendingFocusLetsChimeRingThenResumesMusicAndSchedulesNextOrders()
    async throws
  {
    let name = "TinyShift.AudioSessionTest.\(UUID())"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let output = Output()
    let clock = SessionClock {
      MainActor.assumeIsolated { Date(timeIntervalSinceReferenceDate: 800_000_000 + output.time) }
    }
    let model = Model(
      defaults: defaults, store: nil, allowSystemAlerts: false, clock: clock, soundOutput: output)
    var chimes = 0
    model.reminder.playCompletion = { chimes += 1 }
    XCTAssertTrue(model.sound)
    model.focusMinutes = 1
    model.start(.focus)
    output.time = 60
    model.tick()
    XCTAssertEqual(chimes, 1)
    XCTAssertFalse(model.audio.isPlaying)
    output.time = 63
    model.tick()
    XCTAssertTrue(model.audio.isPlaying)
    XCTAssertNil(model.audio.nextWake)
    XCTAssertEqual(output.lastStart, 63)
    output.time = 68
    model.tick()
    XCTAssertNotNil(model.audio.nextWake)
    output.time = 112.99
    model.audio.advance()
    XCTAssertEqual(output.events, [.sugarSnow, .sugarSnow, .tongs])
    output.time = 120
    model.tick()
    XCTAssertEqual(model.sold, 2)
    output.time = 428
    model.tick()
    XCTAssertEqual(model.sold, 7)
    XCTAssertEqual(output.lastStart, 63)
    XCTAssertNotNil(model.audio.nextWake)
    XCTAssertEqual(chimes, 1)
    model.confirmCompletion()
    XCTAssertNil(model.audio.nextWake)
    XCTAssertFalse(model.audio.isPlaying)
    XCTAssertEqual(model.records.first?.duration, 428)
  }

  @MainActor func testSongPreferenceHasAStableFallbackAndSurvivesRestart() throws {
    let name = "TinyShift.PlaylistTest.\(UUID())"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    XCTAssertNil(SoundMix(defaults: defaults).track)
    for invalid in ["Tongs", "Missing"] {
      defaults.set(invalid, forKey: "shop.track")
      XCTAssertNil(SoundMix(defaults: defaults).track)
    }
    let model = Model(defaults: defaults, store: nil, allowSystemAlerts: false)
    model.mix.track = .cornerLatte
    let again = Model(defaults: defaults, store: nil, allowSystemAlerts: false)
    XCTAssertEqual(again.mix.track, .cornerLatte)
    again.mix.track = nil
    XCTAssertNil(SoundMix(defaults: defaults).track)
    XCTAssertNil(defaults.object(forKey: "shop.track"))
    again.mix.track = .tray
    XCTAssertNil(again.mix.track)
  }

  @MainActor func testLiveSongChangeKeepsOrderClockAndHonorsMuteAndPause() async {
    let output = Output()
    var mix = SoundMix()
    let audio = ShopAudio(output: output, mix: mix)
    defer { audio.stop() }
    let plan = MarketPlan(minutes: 1, seed: 71)
    audio.play(market: .spring, plan: plan, until: 60) { output.time }
    mix.track = .sugarSnow
    audio.setMix(mix)
    XCTAssertEqual(output.events, [.sugarSnow])
    output.time = plan.orders[0].grip(0) - 0.1
    mix.track = .morningPages
    audio.setMix(mix)
    XCTAssertEqual(output.lastStart, output.time)
    output.time += 0.12
    audio.advance()
    mix.track = .wheatPath
    audio.setMix(mix)
    XCTAssertEqual(output.events, [.sugarSnow, .morningPages, .tongs, .wheatPath])
    mix.music = false
    audio.setMix(mix)
    mix.track = .cloudDrift
    audio.setMix(mix)
    XCTAssertTrue(output.stopped.contains(.music))
    XCTAssertEqual(output.events.last, .wheatPath)
    mix.music = true
    audio.setMix(mix)
    XCTAssertEqual(output.lastStart, output.time)
    XCTAssertEqual(output.events.last, .cloudDrift)
    audio.stop()
    mix.track = .cornerLatte
    audio.setMix(mix)
    XCTAssertEqual(output.events.last, .cloudDrift)
    audio.play(market: .evening, plan: nil, until: 120) { output.time }
    XCTAssertEqual(output.events.last, .cornerLatte)
    mix.toggleMute()
    audio.setMix(mix)
    mix.track = nil
    audio.setMix(mix)
    XCTAssertTrue(output.stopped.contains(.music))
    mix.toggleMute()
    audio.setMix(mix)
    XCTAssertEqual(output.events.last, .lamplight)
    XCTAssertEqual(output.lastStart, output.time)
  }

  func testEveryBundledSoundDecodesAndHasHeadroom() throws {
    let secondsByTrack: [BakerySound: Double] = [
      .sugarSnow: 122.88, .lamplight: 143.36, .morningPages: 163.840,
      .wheatPath: 147.456, .cornerLatte: 138.240, .cloudDrift: 163.840,
    ]
    for sound in BakerySound.allCases {
      let url = try XCTUnwrap(SoundLibrary.url(for: sound))
      let file = try AVAudioFile(forReading: url)
      XCTAssertEqual(file.processingFormat.sampleRate, 48000)
      XCTAssertEqual(file.processingFormat.channelCount, sound.channel == .music ? 2 : 1)
      let seconds = Double(file.length) / file.processingFormat.sampleRate
      if sound.channel == .music {
        XCTAssertEqual(seconds, try XCTUnwrap(secondsByTrack[sound]), accuracy: 0.001)
        XCTAssertEqual(file.length % 1024, 0)
      } else {
        XCTAssertTrue((0.4...1).contains(seconds))
      }
      let buffer = try XCTUnwrap(
        AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 48000))
      try file.read(into: buffer)
      XCTAssertGreaterThan(buffer.frameLength, 1000)
      let samples = try XCTUnwrap(buffer.floatChannelData)
      for channel in 0..<Int(buffer.format.channelCount) {
        let frames = UnsafeBufferPointer(start: samples[channel], count: Int(buffer.frameLength))
        let peak = frames.reduce(Float(0)) { max($0, abs($1)) }
        XCTAssertTrue((0.01..<0.8).contains(peak), "\(sound) peak \(peak)")
      }
    }
  }
}
