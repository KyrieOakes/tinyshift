import AppKit
import SpriteKit

extension ArtBook {
  /// A matte for the near forearm of each reaching pose on FoxCarry.
  /// The whole pose is drawn behind the baskets. Repeat these exact pixels at
  /// the same waist pivot in front of the baguettes, just beneath the pastry.
  static func frontArms(_ image: CGImage, anchors: [[Int]]) -> [Int: Cell] {
    let edges: [[(Int, Int)]] = [
      [
        (192, 70), (203, 49), (236, 41), (267, 57), (284, 81), (290, 103), (296, 125), (291, 142),
        (351, 187), (366, 205), (357, 219), (338, 216), (336, 233), (319, 234), (271, 159),
        (244, 158),
        (225, 144), (218, 130), (200, 120), (189, 100),
      ],
      [
        (178, 73), (185, 49), (217, 31), (257, 41), (278, 65), (291, 83), (291, 106), (338, 118),
        (366, 126), (384, 134), (391, 145), (388, 153), (362, 146), (332, 138), (372, 156),
        (379, 164), (371, 173), (350, 169), (282, 129), (267, 136), (244, 136), (224, 122),
        (204, 117), (185, 101),
      ],
      [
        (174, 57), (187, 31), (220, 16), (249, 19), (269, 39), (286, 47), (291, 63), (355, 58),
        (371, 52),
        (392, 55), (400, 63), (396, 72), (359, 71), (324, 72), (356, 76), (386, 77), (399, 84),
        (391, 94),
        (363, 94), (288, 85), (275, 95), (247, 100), (216, 105), (191, 97), (177, 80),
      ],
      [
        (223, 49), (232, 23), (263, 8), (304, 7), (333, 17), (355, 25), (376, 35), (379, 48),
        (433, 41), (466, 34), (489, 38), (494, 48), (488, 54), (456, 52), (439, 56), (384, 59),
        (446, 62),
        (479, 58), (493, 63), (481, 76), (448, 75), (375, 71), (359, 86), (320, 90), (299, 99),
        (267, 94), (239, 79),
      ],
      [
        (222, 56), (234, 34), (268, 22), (309, 24), (340, 33), (353, 48), (376, 59), (386, 72),
        (386, 85),
        (461, 104), (486, 112), (494, 125), (487, 130), (458, 121), (390, 96), (422, 111),
        (468, 131),
        (485, 143), (478, 154), (460, 151), (383, 109), (356, 120), (331, 118), (315, 110),
        (286, 113),
        (269, 105), (245, 98), (228, 83),
      ],
    ]
    let side = 512
    guard image.width == 3 * side, image.height == 2 * side, anchors.count >= edges.count else {
      return [:]
    }
    var result: [Int: Cell] = [:]
    for (index, path) in edges.enumerated() {
      let x = index % 3 * side
      let y = index / 3 * side
      let bounds = CGRect(x: x, y: y, width: side, height: side)
      guard let part = image.cropping(to: bounds),
        let ctx = CGContext(
          data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
          space: CGColorSpace(name: CGColorSpace.sRGB)!,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { continue }
      // Edge coordinates are authored in the lower half of each 512 px cell.
      ctx.addLines(between: path.map { Point(x: $0.0, y: 256 - $0.1) })
      ctx.closePath()
      ctx.clip()
      ctx.draw(part, in: CGRect(x: 0, y: 0, width: side, height: side))
      guard let arm = ctx.makeImage() else { continue }
      let texture = SKTexture(cgImage: arm)
      texture.filteringMode = .linear
      let pivot = anchors[index]
      result[index] = Cell(
        texture: texture, values: [x, y, x + side, y + side, pivot[4], pivot[5]])
    }
    return result
  }
}
