import AppKit
import ImageIO
import SpriteKit
import TinyShiftCore

public enum BakeryArt {
  // SwiftPM provides Bundle.module in development. The app embeds Art directly
  // in Contents/Resources so no build directory is needed after installation.
  public static var directory: URL {
    Bundle.main.url(forResource: "Art", withExtension: nil)
      ?? Bundle.module.url(forResource: "Art", withExtension: nil)!
  }

  public static func image(_ name: String, pixelLimit: Int? = nil) -> NSImage {
    let url = directory.appendingPathComponent(name + ".png")
    if let pixelLimit, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let small = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceThumbnailMaxPixelSize: pixelLimit,
          kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    {
      return NSImage(cgImage: small, size: .zero)
    }
    guard let result = NSImage(contentsOf: url) else { preconditionFailure("Missing \(url)") }
    return result
  }

  public static func backdrop(_ market: Market) -> String {
    market == .spring ? "Spring" : "Evening"
  }
}

typealias Point = CGPoint

extension CGPoint {
  func offset(_ dx: Double, _ dy: Double) -> Point { Point(x: x + dx, y: y + dy) }
  func toward(_ other: Point, fraction: Double) -> Point {
    let u = min(1, max(0, fraction))
    return offset((other.x - x) * u, (other.y - y) * u)
  }
}

func ease(_ raw: Double) -> Double {
  let t = min(1, max(0, raw))
  return t * t * (3 - 2 * t)
}

/// Pixel coordinates in Frames.json are relative to the upper-left of the atlas.
/// Pivots keep waist and foot positions fixed even when a pose extends a paw outside its cell.
struct Cell {
  let texture: SKTexture
  let size: CGSize
  let origin: Point
  let tip: Point?

  init(texture: SKTexture, values v: [Int]) {
    let d = v.map { Double($0) }
    let w = d[2] - d[0]
    let h = d[3] - d[1]
    let x = d.count >= 6 ? d[4] - d[0] : w * 0.5
    let y = d.count >= 6 ? d[5] - d[1] : h * 0.5
    self.size = CGSize(width: w, height: h)
    self.texture = texture
    self.origin = Point(x: x / w, y: 1 - y / h)
    self.tip = d.count == 8 ? Point(x: d[6] - d[0] - x, y: d[7] - d[1] - y) : nil
  }

  init(texture: SKTexture) {
    self.texture = texture
    self.size = texture.size()
    self.origin = Point(x: 0.5, y: 0.5)
    self.tip = nil
  }
}

/// A scene owns just the textures it touches. Pose frames share the parent texture.
@MainActor final class ArtBook {
  private static let frames: [String: [[Int]]] = {
    do {
      let url = BakeryArt.directory.appendingPathComponent("Frames.json")
      return try JSONDecoder().decode([String: [[Int]]].self, from: Data(contentsOf: url))
    } catch { preconditionFailure("Invalid animation sheet: \(error)") }
  }()

  private var assets: [String: [Cell]] = [:]
  private(set) var arms: [Int: Cell] = [:]
  private var eyelids: [Int: Cell] = [:]

  func closedEye(_ guest: Guest) -> Cell? {
    let index = guest.rawValue * 3 + 1
    if assets["StreetGaze"] == nil { _ = get("StreetGaze") }
    return eyelids[index]
  }

  /// Reuse the decoded walking sheet. Each 38 px patch covers only an eye,
  /// with a feathered edge to keep the surrounding fur and head still.
  private static func closedEye(_ image: CGImage, frame: [Int]) -> Cell? {
    guard frame.count == 8 else { return nil }
    let bounds = CGRect(x: frame[6] - 19, y: frame[7] - 19, width: 38, height: 38)
    let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let patch = image.cropping(to: bounds),
      let ctx = CGContext(
        data: nil, width: 38, height: 38, bitsPerComponent: 8, bytesPerRow: 0,
        space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
      let alpha = CGGradient(
        colorsSpace: rgb, colors: [NSColor.white.cgColor, NSColor.clear.cgColor] as CFArray,
        locations: nil)
    else { return nil }
    ctx.draw(patch, in: CGRect(x: 0, y: 0, width: 38, height: 38))
    let middle = Point(x: 19, y: 19)
    ctx.setBlendMode(.destinationIn)
    ctx.drawRadialGradient(
      alpha, startCenter: middle, startRadius: 12, endCenter: middle, endRadius: 19,
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    guard let eye = ctx.makeImage() else { return nil }
    return Cell(texture: SKTexture(cgImage: eye))
  }

  func get(_ name: String, _ index: Int = 0, distant: Bool = false) -> Cell {
    let key = distant ? name + "-distance" : name
    if let cached = assets[key] { return cached[index] }
    let url = BakeryArt.directory.appendingPathComponent(name + ".png")
    guard let data = CGImageSourceCreateWithURL(url as CFURL, nil),
      let cg = CGImageSourceCreateImageAtIndex(data, 0, nil)
    else { preconditionFailure("Missing art \(name)") }
    // A separate, softer sampling scale for the street in the distance.
    // Resample once when the sheet is loaded. No full-scene blur or per-frame filtering.
    let working: CGImage
    let downsample: Double
    switch name {
    case "Goods", "Aprons": downsample = 627 / Double(cg.width)
    case "Strollers", "Neighbors": downsample = distant ? 0.115 : 0.56
    default: downsample = 1
    }
    let w = Int((Double(cg.width) * downsample).rounded())
    let h = Int((Double(cg.height) * downsample).rounded())
    if downsample < 1,
      let ctx = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    {
      ctx.interpolationQuality = .high
      ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
      working = ctx.makeImage() ?? cg
    } else {
      working = cg
    }
    if name == "FoxCarry", let anchors = Self.frames[name] {
      arms = Self.frontArms(cg, anchors: anchors)
    }
    if name == "StreetGaze", let frames = Self.frames[name] {
      for i in stride(from: 1, to: frames.count, by: 3) {
        eyelids[i] = Self.closedEye(cg, frame: frames[i])
      }
    }
    let whole = SKTexture(cgImage: working)
    whole.filteringMode = .linear
    whole.usesMipmaps = name == "Goods" || name == "Aprons"
    let width = Double(cg.width)
    let height = Double(cg.height)
    let cells: [Cell]
    if let frames = Self.frames[name] {
      cells = frames.map { f in
        let bounds = CGRect(
          x: Double(f[0]) / width, y: 1 - Double(f[3]) / height,
          width: Double(f[2] - f[0]) / width, height: Double(f[3] - f[1]) / height)
        let part = SKTexture(rect: bounds, in: whole)
        part.filteringMode = .linear
        part.usesMipmaps = name == "Goods" || name == "Aprons"
        return Cell(texture: part, values: f)
      }
    } else {
      cells = [Cell(texture: whole)]
    }
    assets[key] = cells
    return cells[index]
  }

  lazy var bakers = BakerArt()
  lazy var springCorner = Self.shopCorner(.spring)
  lazy var eveningCorner = Self.shopCorner(.evening)
  lazy var trees = Self.distantEdge(.spring)
  lazy var bridge = Self.distantEdge(.evening)
  lazy var flowers = Self.flowersInFront()
  lazy var ripple = Cell(
    texture: SKTexture(
      image:
        NSImage(size: CGSize(width: 170, height: 31), flipped: false) { area in
          NSColor.white.setStroke()
          let edge = NSBezierPath(ovalIn: area.insetBy(dx: 3, dy: 3))
          edge.lineWidth = 2.2
          edge.stroke()
          return true
        }))
  lazy var shade = radial(color: NSColor(srgbRed: 0.15, green: 0.045, blue: 0, alpha: 1))
  lazy var glow = radial(color: NSColor(srgbRed: 1, green: 0.8, blue: 0.36, alpha: 1))
  lazy var petal = Cell(
    texture: SKTexture(
      image: NSImage(size: CGSize(width: 40, height: 24), flipped: false) { rect in
        NSColor(srgbRed: 1, green: 0.79, blue: 0.78, alpha: 0.92).setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2)).fill()
        return true
      }))
  lazy var lettering: Cell = {
    let image = NSImage(size: CGSize(width: 1170, height: 158), flipped: false) { rect in
      let title = NSAttributedString(
        string: Market.shopName,
        attributes: [
          .font: NSFont(name: "STSongti-SC-Black", size: 110) ?? NSFont.boldSystemFont(ofSize: 106),
          .kern: 2,
          .foregroundColor: NSColor(srgbRed: 0.36, green: 0.145, blue: 0.056, alpha: 1),
        ])
      let size = title.size()
      title.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
      return true
    }
    return Cell(texture: SKTexture(image: image))
  }()
  private func radial(color: NSColor) -> Cell {
    let img = NSImage(size: CGSize(width: 160, height: 160), flipped: false) { rect in
      let gradient = NSGradient(starting: color, ending: color.withAlphaComponent(0))
      gradient?.draw(
        fromCenter: NSPoint(x: 80, y: 80), radius: 0,
        toCenter: NSPoint(x: 80, y: 80), radius: 80, options: [])
      return true
    }
    return Cell(texture: SKTexture(image: img))
  }
}
