import AppKit
import SpriteKit

/// Small cutouts prepared once for this scene. Each expression keeps exactly the same
/// neck pivot. The fox and rabbit retain the original eyes, cheek fur and headwear.
@MainActor final class BakerArt {
  let fox: [Cell]
  let rabbit: [Cell]
  let upperJaw: Cell
  let lowerJaw: Cell
  let bagFront: Cell
  let foxPad: Cell
  let bunnyPad: Cell
  let foxSleeve: Cell
  let bunnySleeve: Cell

  init() {
    let t = Self.source("Tomato")
    let b = Self.source("Bunny")
    let f = Self.source("FoxTail")
    let a = Self.source("Aprons")
    // Outlines stop at the collar. The parts higher up already have a soft alpha edge.
    let foxChin = [
      (134, 0), (392, 0), (392, 183), (354, 191), (334, 198), (319, 203), (295, 207),
      (268, 210), (241, 210), (216, 208), (199, 204), (179, 198), (163, 190),
      (155, 181), (149, 170), (147, 161), (148, 150), (154, 137), (149, 124), (140, 99),
    ]
    let bunnyChin = [
      (34, 0), (391, 0), (391, 224), (328, 222), (307, 209), (297, 202), (270, 207),
      (234, 210), (205, 209), (187, 208), (174, 230), (162, 244), (146, 254), (129, 258),
      (34, 258),
    ]
    fox = [false, true].flatMap { quiet in
      [false, true].map { blink in
        Self.cut(
          t, rect: [132, 2, 393, 215], origin: (264, 207), path: foxChin,
          offset: blink ? (406, 0) : (0, 0),
          patch: quiet ? (f, CGRect(x: 287, y: 147, width: 42, height: 42), 2, 18) : nil)
      }
    }
    rabbit = [false, true].flatMap { quiet in
      [false, true].map { blink in
        Self.cut(
          b, rect: [34, 4, 389, 262], origin: (237, 205), path: bunnyChin,
          offset: blink ? (390, 0) : (0, 0),
          patch: quiet ? (b, CGRect(x: 266, y: 134, width: 43, height: 44), 394, 410) : nil)
      }
    }
    // A turn of the wrist reveals the same little pads as the original waving poses.
    foxPad = Self.cut(
      t, rect: [1153, 980, 1222, 1048], origin: (1189, 1015),
      path: [
        (1159, 1005), (1172, 989), (1188, 983), (1203, 985), (1214, 994), (1219, 1005),
        (1216, 1019), (1203, 1037), (1191, 1044), (1172, 1039), (1160, 1028),
      ])
    bunnyPad = Self.cut(
      b, rect: [1158, 138, 1204, 190], origin: (1179, 166),
      path: [
        (1161, 166), (1166, 150), (1177, 144), (1190, 144), (1198, 157), (1196, 171),
        (1185, 185), (1172, 185), (1160, 177),
      ])
    // The upper arm ends inside the sleeve. Keep the one visible cuff at the wrist.
    foxSleeve = Self.cut(
      a, rect: [72, 450, 344, 693], origin: (219, 553),
      path: [(72, 450), (344, 450), (344, 635), (290, 687), (164, 692), (72, 667)])
    bunnySleeve = Self.cut(
      a, rect: [451, 450, 773, 707], origin: (619, 570),
      path: [(451, 450), (773, 450), (773, 662), (714, 695), (601, 705), (507, 692), (451, 660)])
    // Scalloped jaws share one hinge. The paw covers their seam, the croissant sits
    // between them. The rear jaw is always on the far side of the bread.
    upperJaw = Self.cut(
      a, rect: [812, 919, 1243, 1069], origin: (854, 1058),
      path: [(812, 918), (1244, 918), (1244, 1037), (1040, 1037), (919, 1054), (812, 1068)])
    lowerJaw = Self.cut(
      a, rect: [812, 1042, 1246, 1167], origin: (854, 1058),
      path: [
        (812, 1066), (904, 1052), (925, 1048), (1060, 1050), (1245, 1051), (1245, 1168),
        (812, 1168),
      ])
    bagFront = Self.cut(
      a, rect: [872, 450, 1193, 831], origin: (1030, 640),
      path: [
        (873, 484), (906, 486), (955, 539), (1101, 530), (1142, 519), (1176, 503),
        (1193, 501), (1193, 830), (872, 830),
      ])
  }

  private static func source(_ name: String) -> CGImage {
    BakeryArt.image(name).cgImage(forProposedRect: nil, context: nil, hints: nil)!
  }

  /// Source coordinates use the same top-left convention as Frames.json. Closed
  /// mouths come from the existing listening poses, so a syllable changes only the muzzle.
  private static func cut(
    _ source: CGImage, rect: [Int], origin: (Int, Int),
    path: [(Int, Int)], offset: (Int, Int) = (0, 0), patch: (CGImage, CGRect, Int, Int)? = nil
  ) -> Cell {
    let w = rect[2] - rect[0]
    let h = rect[3] - rect[1]
    let ctx = CGContext(
      data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.addLines(between: path.map { CGPoint(x: $0.0 - rect[0], y: rect[3] - $0.1) })
    ctx.closePath()
    ctx.clip()
    func draw(_ sheet: CGImage, dx: Int, dy: Int) {
      ctx.draw(
        sheet,
        in: CGRect(
          x: -rect[0] - dx, y: rect[3] - sheet.height + dy, width: sheet.width, height: sheet.height
        ))
    }
    draw(source, dx: offset.0, dy: offset.1)
    if let (photo, box, dx, dy) = patch {
      ctx.addEllipse(
        in: CGRect(
          x: box.minX - CGFloat(rect[0]), y: CGFloat(rect[3]) - box.maxY, width: box.width,
          height: box.height))
      ctx.clip()
      draw(photo, dx: dx, dy: dy)
    }
    let texture = SKTexture(cgImage: ctx.makeImage()!)
    texture.filteringMode = .linear
    texture.usesMipmaps = true
    return Cell(texture: texture, values: rect + [origin.0, origin.1])
  }
}
