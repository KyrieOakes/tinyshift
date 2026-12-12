import AVFoundation
import BakeryScene
import TinyShiftCore

/// Offline movie soundtrack for the selected range only. No audio device or
/// window is opened. Use the same files, cue times and gains as live playback.
enum ProofAudio {
  static func write(_ score: Soundtrack, start: Double, duration: Double, end: Double, to url: URL)
    throws
  {
    guard !FileManager.default.fileExists(atPath: url.path) else {
      throw CocoaError(.fileWriteFileExists)
    }
    let hz = 48000.0
    guard duration > 0, duration <= 180, start >= 0, start < end else {
      throw NSError(domain: "Choose up to 180 seconds within a session for --audio", code: 2)
    }
    let frames = Int((duration * hz).rounded())
    let length = min(frames, Int(((end - start) * hz).rounded()))
    func samples(_ asset: BakerySound) throws -> AVAudioPCMBuffer {
      guard let path = SoundLibrary.url(for: asset) else { throw CocoaError(.fileNoSuchFile) }
      let source = try AVAudioFile(forReading: path)
      let format = source.processingFormat
      guard format.sampleRate == hz, format.channelCount == (asset.channel == .music ? 2 : 1),
        let buffer = AVAudioPCMBuffer(
          pcmFormat: format, frameCapacity: AVAudioFrameCount(source.length))
      else {
        throw CocoaError(.fileReadCorruptFile)
      }
      try source.read(into: buffer)
      guard buffer.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }
      return buffer
    }

    let song = try samples(score.music)
    let buffer = AVAudioPCMBuffer(pcmFormat: song.format, frameCapacity: AVAudioFrameCount(frames))!
    buffer.frameLength = buffer.frameCapacity
    let data = buffer.floatChannelData!
    let loop = Int(song.frameLength)
    let offset = Int((start * hz).rounded()) % loop
    let level = Float(Soundtrack.defaultVolume)
    let gain = level * SoundChannel.music.relativeGain
    for i in 0..<frames {
      let t = Double(i) / hz
      let ramp = max(0, min(1, t / Soundtrack.fadeIn, (end - start - t) / Soundtrack.fadeOut))
      let index = (offset + i) % loop
      for ch in 0..<2 {
        data[ch][i] = song.floatChannelData![ch][index] * gain * Float(ramp)
      }
    }
    for cue in score.cues where cue.at >= start && cue.at < min(start + duration, end) {
      let first = Int(((cue.at - start) * hz).rounded())
      let sound = try samples(cue.sound)
      let count = min(length - first, Int(sound.frameLength))
      let gain = level * cue.sound.channel.relativeGain
      for i in 0..<count {
        let mono = sound.floatChannelData![0][i] * gain
        data[0][first + i] += mono
        data[1][first + i] += mono
      }
    }
    var settings = song.format.settings
    settings[AVLinearPCMIsNonInterleaved] = false
    let out = try AVAudioFile(forWriting: url, settings: settings)
    try out.write(from: buffer)
  }
}
