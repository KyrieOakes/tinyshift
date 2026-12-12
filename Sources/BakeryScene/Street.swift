import AppKit
import SpriteKit
import TinyShiftCore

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

/// A foreground fragment of the actual backdrop, in the original pixel space.
/// Only the small overlap regions are retained, not another full background.
struct SceneryPiece {
  let cell: Cell
  let center: Point
}

extension ArtBook {
  private static func foreground(
    _ market: Market, box: CGRect, outlines: [[(Int, Int)]]
  ) -> SceneryPiece {
    let ctx = CGContext(
      data: nil, width: Int(box.width), height: Int(box.height), bitsPerComponent: 8,
      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let image = BakeryArt.image(BakeryArt.backdrop(market))
      .cgImage(forProposedRect: nil, context: nil, hints: nil)!
    for points in outlines {
      ctx.addLines(
        between: points.map {
          CGPoint(x: Double($0.0) - box.minX, y: box.maxY - Double($0.1))
        })
      ctx.closePath()
    }
    ctx.clip()
    ctx.draw(image, in: CGRect(x: -box.minX, y: box.maxY - 992, width: 1585, height: 992))
    return SceneryPiece(
      cell: Cell(texture: SKTexture(cgImage: ctx.makeImage()!)),
      center: CGPoint(x: box.midX, y: box.midY))
  }

  static func shopCorner(_ market: Market) -> SceneryPiece {
    if market == .spring {
      return foreground(
        market, box: CGRect(x: 518, y: 292, width: 360, height: 416),
        outlines: [
          [
            (518, 292), (823, 292), (821, 442), (825, 452), (821, 480), (821, 541),
            (872, 550), (871, 566), (852, 567), (851, 596), (836, 611), (837, 702), (518, 707),
          ]
        ])
    }
    return foreground(
      market, box: CGRect(x: 542, y: 500, width: 366, height: 411),
      outlines: [
        [
          (542, 500), (886, 500), (888, 682), (898, 690), (902, 727), (890, 728), (889, 903),
          (542, 911),
        ]
      ])
  }

  static func distantEdge(_ market: Market) -> SceneryPiece {
    if market == .spring {
      // The alley vanishes around the tree and the garden wall.
      return foreground(
        market, box: CGRect(x: 1081, y: 283, width: 242, height: 261),
        outlines: [
          [
            (1094, 283), (1108, 343), (1090, 371), (1102, 384), (1090, 397), (1110, 403),
            (1115, 422), (1143, 426), (1159, 418), (1164, 433), (1158, 455), (1148, 466),
            (1143, 489), (1124, 501), (1140, 538), (1323, 544), (1323, 283),
          ]
        ])
    }
    // Pots at the entrance to the quay. The lit handrail is between the camera and feet.
    return foreground(
      market, box: CGRect(x: 834, y: 574, width: 751, height: 266),
      outlines: [
        [
          (834, 574), (941, 574), (973, 604), (995, 636), (1004, 683), (1033, 678),
          (1042, 694), (1052, 692), (1059, 703), (1074, 709), (1069, 727), (1063, 754),
          (1054, 762), (1047, 768), (1042, 790), (1017, 798), (1001, 838), (834, 840),
        ],
        [
          (1200, 781), (1202, 734), (1217, 730), (1218, 709), (1225, 704), (1230, 716),
          (1235, 723), (1245, 717), (1253, 710), (1264, 710), (1272, 705), (1280, 704),
          (1290, 696), (1323, 683), (1360, 675), (1393, 670), (1420, 670), (1453, 673),
          (1493, 681), (1534, 696), (1585, 712), (1585, 812), (1200, 812),
        ],
      ])
  }
}
