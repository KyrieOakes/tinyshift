import AppKit
import SpriteKit
import TinyShiftCore

/// The stage is expressed in the same top-left pixel coordinates in which the art was authored.
@MainActor public final class MarketScene: SKScene {
  public static let artSize = CGSize(width: 1585, height: 992)
  let art = ArtBook()
  let market: Market
  private(set) var plan: MarketPlan?
  private(set) var visits: [Visit]
  private(set) var neighbors: StreetLife?
  var dusk: Bool { market == .evening }
  var time = 0.0
  var answering: Double?
  var replying = false
  public var reducedMotion = false
  public var playback: PlaybackRate = .normal
  public var elapsedTime: (() -> TimeInterval)?
  private var sprites: [SKSpriteNode] = []
  private var used = 0
  private let eveningTint = NSColor(srgbRed: 0.88, green: 0.47, blue: 0.31, alpha: 1)

  private let morningMist = NSColor(srgbRed: 1, green: 0.89, blue: 0.78, alpha: 1)
  private let eveningMist = NSColor(srgbRed: 0.34, green: 0.30, blue: 0.48, alpha: 1)

  public init(market: Market, plan: MarketPlan?, trial: TrialClip? = nil) {
    self.market = market
    self.plan = trial?.plan ?? plan
    neighbors = self.plan.map { StreetLife(plan: $0, market: market) }
    if let trial {
      visits = [trial.visit]
    } else if let plan {
      visits = plan.orders.indices.map { Visit(plan: plan, index: $0, market: market) }
    } else {
      visits = []
    }
    super.init(size: Self.artSize)
    self.scaleMode = .fill
    self.backgroundColor = .clear
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  /// Keep the live canvas, character textures and ambient clock across refills.
  public func restock(_ batch: MarketPlan) {
    guard batch.duration != plan?.duration else { return }
    plan = batch
    visits = batch.orders.indices.map { Visit(plan: batch, index: $0, market: market) }
    neighbors = StreetLife(plan: batch, market: market)
  }

  public override func update(_ currentTime: TimeInterval) {
    if let elapsedTime { present(elapsed: elapsedTime()) }
  }

  /// Seekable, deterministic and shared by the live view and the offline preview renderer.
  public func present(elapsed: TimeInterval) {
    time = max(0, elapsed)
    used = 0
    stamp(art.get(BakeryArt.backdrop(market)), Point(x: 792.5, y: 496))
    stamp(
      art.lettering, dusk ? Point(x: 597, y: 150) : Point(x: 547, y: 106),
      width: dusk ? 247 : 333, angle: dusk ? 0.079 : 0.026)
    answering = nil
    replying = false
    if !reducedMotion { streetLife() }
    street()
    if let plan {
      let frame = plan.snapshot(at: elapsed)
      serving(plan, frame)
      visitors()
    } else {
      resting()
      if !dusk && !reducedMotion { fountain() }
    }
    if !reducedMotion { petals() }
    for i in used..<sprites.count { sprites[i].isHidden = true }
  }

  @discardableResult
  func stamp(
    _ cell: Cell, _ p: Point, scale: Double = 1, width: Double? = nil, height: Double? = nil,
    angle: Double = 0, alpha: Double = 1, mirror: Bool = false, warm: Bool = false,
    additive: Bool = false, lane: Crossing.Lane? = nil
  ) -> Point? {
    if used == sprites.count {
      let node = SKSpriteNode()
      node.zPosition = CGFloat(used)
      node.color = eveningTint
      addChild(node)
      sprites.append(node)
    }
    let node = sprites[used]
    used += 1
    let changed = node.texture !== cell.texture
    if changed { node.texture = cell.texture }
    let sx = (width.map { $0 / cell.size.width } ?? scale) * (mirror ? -1 : 1)
    let sy = height.map { $0 / cell.size.height } ?? abs(sx)
    // SpriteKit size writes are relative to the current scale. Clear the previous pose first.
    if changed {
      node.xScale = 1
      node.yScale = 1
      node.size = cell.size
      node.anchorPoint = cell.origin
    }
    if node.xScale != sx { node.xScale = sx }
    if node.yScale != sy { node.yScale = sy }
    if node.zRotation != -angle { node.zRotation = -angle }
    let position = Point(x: p.x, y: size.height - p.y)
    if node.position != position { node.position = position }
    if node.isHidden { node.isHidden = false }
    if node.alpha != alpha { node.alpha = alpha }
    let blend: SKBlendMode = additive ? .add : .alpha
    if node.blendMode != blend { node.blendMode = blend }
    let tint: CGFloat
    let shade: NSColor
    switch lane {
    case .far:
      tint = dusk ? 0.38 : 0.19
      shade = dusk ? eveningMist : morningMist
    case .near:
      tint = dusk ? 0.16 : 0.048
      shade = dusk ? eveningMist : morningMist
    case nil:
      tint = warm && dusk ? 0.135 : 0
      shade = eveningTint
    }
    if tint > 0 && node.color != shade { node.color = shade }
    if node.colorBlendFactor != tint { node.colorBlendFactor = tint }
    guard let tip = cell.tip else { return nil }
    return p.offset(
      tip.x * sx * cos(angle) - tip.y * sy * sin(angle),
      tip.x * sx * sin(angle) + tip.y * sy * cos(angle))
  }

  func shadow(_ p: Point, _ width: Double, _ height: Double, _ alpha: Double = 0.63) {
    stamp(art.shade, p, width: width, height: height, alpha: alpha)
  }

  func street() {
    let lights: [(Int, Int)] =
      dusk
      ? [(107, 314), (202, 318), (383, 309), (589, 297), (815, 328), (958, 313)]
      : [(118, 318), (163, 225), (270, 257), (490, 258), (710, 258), (803, 253)]
    for (i, light) in lights.enumerated() {
      let gain = reducedMotion ? 0.0 : 0.08 * sin(time * 1.4 + Double(i))
      let w = Double(i == 0 ? 145 : 96)
      stamp(
        art.glow, Point(x: light.0, y: light.1), width: w,
        alpha: (dusk ? 0.38 : 0.12) + gain, additive: true)
    }
  }

  func petals() {
    for i in 0..<14 {
      let k = Double(i)
      let speed = 14 + (i * 17 % 13)
      let step = (time / Double(speed) + k * 0.376).truncatingRemainder(dividingBy: 1)
      let x = (k * 254.7 + 130).truncatingRemainder(dividingBy: 1600)
      let y = step * 1060 - 34
      let p = Point(x: x + 42 * sin(step * 11 + k) + step * 78, y: y)
      let w = 6 + Double(i % 4) * 3
      stamp(
        art.petal, p, width: w, height: 2 + 0.35 * w * abs(sin(time + k)),
        angle: step * 9 - k, alpha: 0.28 + Double(i % 3) * 0.19, warm: true)
    }
  }
}
