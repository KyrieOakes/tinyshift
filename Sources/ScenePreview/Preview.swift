import AppKit
import BakeryScene
import ImageIO
import Metal
import SpriteKit
import TinyShiftCore
import UniformTypeIdentifiers

/// Offline proofs render the actual SpriteKit scene. No window, user defaults, notifications or study records.
@main @MainActor
struct Preview {
  static func main() throws {
    let arguments = CommandLine.arguments
    func value(_ name: String, _ fallback: String) -> String {
      guard let i = arguments.firstIndex(of: "--" + name), i + 1 < arguments.count else {
        return fallback
      }
      return arguments[i + 1]
    }
    let raw = arguments.contains("--raw")
    let target = URL(fileURLWithPath: value("output", "dist/proofs"), isDirectory: true)
    if !raw && !arguments.contains("--soundtrack") && !arguments.contains("--audio") {
      try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    }
    let seed = UInt64(value("seed", "71")) ?? 71
    let market = Market(rawValue: value("market", "spring")) ?? .spring
    let minutes = Int(value("minutes", "40")) ?? 40
    let choice = value("trial", "")
    let section = TrialClip.Section(rawValue: choice)
    guard choice.isEmpty || section != nil else {
      throw NSError(domain: "Choose first, last or minute for --trial", code: 2)
    }
    let defaultAnimal = section == .minute ? (market == .spring ? 1 : 3) : section == .last ? 3 : 0
    let animal =
      Guest(rawValue: Int(value("guest", String(defaultAnimal))) ?? defaultAnimal) ?? .bear
    let clip = section.map { TrialClip(market: market, section: $0, guest: animal) }
    let plan = clip?.plan ?? MarketPlan(minutes: minutes, seed: seed)
    let rest = arguments.contains("--rest")
    let selected = value("music", "")
    let track = BakerySound(rawValue: selected)
    guard selected.isEmpty || track?.channel == .music else {
      throw NSError(domain: "Unknown music track", code: 2)
    }
    if arguments.contains("--soundtrack") {
      let score = Soundtrack(market: market, plan: rest ? nil : plan, track: track)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      FileHandle.standardOutput.write(try encoder.encode(score))
      return
    }
    let mode = PlaybackRate(stored: Int(value("rate", value("fps", ""))) ?? 0)
    let fps = Double(value("fps", String(mode.rawValue))) ?? 0
    guard fps > 0 && fps <= 120 else {
      throw NSError(domain: "Invalid preview frame rate", code: 2)
    }
    let count: Int
    if let clip, arguments.contains("--whole") {
      count = Int(ceil(clip.length * fps)) + 1
    } else {
      count = Int(value("frames", "1")) ?? 1
    }

    let scale = Double(value("scale", "1")) ?? 1
    let slots = value("times", "0").split(separator: ",").compactMap { Double($0) }
    guard (1...100000).contains(count), scale >= 0.1, scale <= 4, !slots.isEmpty,
      slots.allSatisfy({ $0.isFinite }), !(rest && clip != nil)
    else {
      throw NSError(domain: "Invalid preview options", code: 2)
    }
    if arguments.contains("--audio") {
      let file = value("audio", "")
      guard slots.count == 1, !file.isEmpty, file.hasSuffix(".wav") else {
        throw NSError(domain: "Use --audio file.wav with one start time", code: 2)
      }
      let start = (clip?.start ?? 0) + slots[0]
      let length = Double(count) / fps
      let end = clip.map { $0.start + $0.length } ?? plan.duration
      try ProofAudio.write(
        Soundtrack(market: market, plan: rest ? nil : plan, track: track),
        start: start, duration: length, end: end, to: URL(fileURLWithPath: file))
      return
    }
    let width = Int((1585 * scale / 2).rounded()) * 2
    let height = Int((992 * scale / 2).rounded()) * 2
    _ = NSApplication.shared
    let stage = MarketScene(market: market, plan: rest ? nil : plan, trial: clip)
    if let clip, !raw {
      print(
        "Trial", clip.guest, "duration", clip.length, "pickup", clip.pick, "delivery", clip.delivery
      )
    }
    stage.reducedMotion = arguments.contains("--reduced-motion")
    stage.playback = mode
    let pass = try RenderPass(width: width, height: height, scene: stage)
    for order in plan.orders where !raw && !rest {
      print(String(format: "%7.2f", order.delivery), order.guest, order.items)
    }
    let start = ContinuousClock.now
    for (block, slot) in slots.enumerated() {
      for index in 0..<count {
        try autoreleasepool {
          let t = (clip?.start ?? 0) + slot + Double(index) / fps
          stage.present(elapsed: t)
          let path = target.appendingPathComponent(
            String(format: "%04d.png", block * count + index))
          try pass.save(to: raw ? nil : path, time: Double(block * count + index) / fps)
        }
      }
    }
    if !raw { print("Rendered", count * slots.count, "frames in", start.duration(to: .now)) }
  }
}

@MainActor final class RenderPass {
  let queue: MTLCommandQueue
  let renderer: SKRenderer
  let texture: MTLTexture
  let width: Int
  let height: Int

  init(width: Int, height: Int, scene: SKScene) throws {
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm,
      width: width, height: height,
      mipmapped: false)
    descriptor.usage = [.shaderRead, .renderTarget]
    descriptor.storageMode = .shared
    guard let device = MTLCreateSystemDefaultDevice(),
      let queue = device.makeCommandQueue(),
      let texture = device.makeTexture(descriptor: descriptor)
    else { throw NSError(domain: "Metal unavailable", code: 10) }
    self.width = width
    self.height = height
    self.queue = queue
    self.texture = texture
    renderer = SKRenderer(device: device)
    renderer.scene = scene
  }

  func save(to url: URL?, time: Double) throws {
    let descriptor = MTLRenderPassDescriptor()
    descriptor.colorAttachments[0].texture = texture
    descriptor.colorAttachments[0].loadAction = .clear
    descriptor.colorAttachments[0].storeAction = .store
    let command = queue.makeCommandBuffer()!
    renderer.update(atTime: time)
    renderer.render(
      withViewport: CGRect(x: 0, y: 0, width: width, height: height),
      commandBuffer: command, renderPassDescriptor: descriptor)
    command.commit()
    command.waitUntilCompleted()
    if let error = command.error { throw error }
    let stride = width * 4
    let ctx = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: stride, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
        | CGBitmapInfo.byteOrder32Little.rawValue)!
    texture.getBytes(
      ctx.data!, bytesPerRow: stride, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    // Optional BGRA stream for piping a whole trial to a video encoder without
    // writing hundreds of large PNGs. Keep standard output strictly binary.
    guard let url else {
      let bytes = Data(bytesNoCopy: ctx.data!, count: stride * height, deallocator: .none)
      try withExtendedLifetime(ctx) { try FileHandle.standardOutput.write(contentsOf: bytes) }
      return
    }
    let dest = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "Write failed", code: 11) }
  }
}
