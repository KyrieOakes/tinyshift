import AppKit
import SpriteKit

extension ArtBook {
  /// Reuse original pixels above the crossing path. Coordinates are local to the
  /// rightmost 586×594 of Spring.png, with y measured downwards like the artwork.
  static func flowersInFront() -> Cell {
    let context = CGContext(
      data: nil, width: 586, height: 594, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let image = BakeryArt.image("Spring").cgImage(forProposedRect: nil, context: nil, hints: nil)!
    func outline(_ path: [(Int, Int)]) {
      context.addLines(between: path.map { CGPoint(x: $0.0, y: 594 - $0.1) })
      context.closePath()
    }
    // The nearer flowers and the two paths of the fountain overlap the pot.
    outline([
      (586, 81), (567, 84), (562, 98), (550, 107), (548, 123), (555, 137), (560, 138),
      (557, 157), (550, 162), (548, 180), (512, 184), (487, 192), (474, 201), (473, 211),
      (493, 225), (505, 251), (529, 266), (543, 270), (544, 289), (553, 295), (526, 352),
      (525, 365), (419, 372), (370, 380), (303, 394), (248, 417), (221, 452), (205, 594),
      (586, 594),
    ])
    outline([
      (193, 282), (199, 270), (208, 269), (211, 258), (231, 254), (241, 263), (249, 244),
      (260, 246), (260, 236), (277, 231), (294, 237), (296, 246), (305, 246), (317, 268),
      (328, 266), (338, 275), (342, 282), (350, 288), (346, 305), (338, 313), (329, 315),
      (312, 310), (309, 322), (328, 322), (338, 331), (334, 349), (321, 345), (315, 362),
      (312, 390), (242, 417), (226, 356), (216, 359), (213, 341), (198, 343), (204, 321),
      (220, 312), (238, 310), (229, 292), (220, 303), (199, 298),
    ])
    outline([
      (489, 219), (472, 229), (464, 256), (456, 280), (451, 333), (448, 384), (454, 386),
      (461, 299), (472, 250), (487, 226),
    ])
    outline([
      (43, 438), (36, 423), (49, 403), (62, 394), (76, 391), (79, 371), (107, 360),
      (138, 369), (128, 386), (152, 376), (171, 378), (199, 395), (197, 427), (181, 430),
      (206, 438), (201, 461), (226, 470), (225, 492), (213, 494), (190, 594), (93, 594),
      (77, 505), (54, 508), (38, 493), (44, 472), (82, 461), (83, 444), (68, 435),
    ])
    context.clip()
    context.draw(image, in: CGRect(x: -999, y: 0, width: 1585, height: 992))
    return Cell(texture: SKTexture(cgImage: context.makeImage()!))
  }
}

extension MarketScene {
  func fountain() {
    // A few moving highlights on the falling stream and small ripples where it lands.
    for i in 0..<5 {
      let u = (time * 0.96 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1)
      let p = Point(x: 1486 - 41 * sqrt(u), y: 620 + 214 * u)
      stamp(art.glow, p, width: 6, height: 21, alpha: sin(u * .pi) * 0.5, additive: true)
    }
    for i in 0..<2 {
      let u = (time * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
      stamp(
        art.ripple, Point(x: 1446, y: 829), width: 39 + 100 * u, height: 7 + 14 * u,
        alpha: sin(u * .pi) * 0.42, additive: true)
    }
  }
}
