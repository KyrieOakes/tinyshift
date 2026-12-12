import Foundation
import TinyShiftCore

struct CounterLayout {
  let dusk: Bool
  // Coordinates are local to each painted counter. Only the fox faces the opposite
  // direction at dusk. Type, the bunny, and interacting hands retain their orientation.
  var foxBase: Point { dusk ? Point(x: 616, y: 666) : Point(x: 340, y: 557) }
  var bunnyBase: Point { dusk ? Point(x: 291, y: 663) : Point(x: 670, y: 545) }
  var foxScale: Double { dusk ? 0.96 : 0.85 }
  var bunnyScale: Double { dusk ? 0.85 : 0.745 }
  var counterScale: Double { dusk ? 1.10 : 1 }
  var trayBase: Point { dusk ? Point(x: 308, y: 675) : Point(x: 654, y: 545) }
  var sign: Double { dusk ? -1 : 1 }

  func bin(_ index: Int) -> Point {
    let i = Double(index)
    return dusk
      ? Point(x: 774 - 162 * i, y: 639 + i * 7)
      : Point(x: 229 + 151 * i, y: 565 - i * 14)
  }

}
extension CGPoint {
  func turned(_ angle: Double) -> Point {
    Point(x: x * cos(angle) - y * sin(angle), y: x * sin(angle) + y * cos(angle))
  }
}

private func bellCurve(
  _ t: Double, _ start: Double, _ crest: Double, _ release: Double,
  _ end: Double
) -> Double {
  ease((t - start) / (crest - start)) * ease((end - t) / (end - release))
}

/// Coordinates are in the painted counter plane. The tongs have a fixed
/// hinge-to-contact distance even as the baker crosses between the baskets.
struct BakerPose {
  let base: Point
  let unit: Double
  let facing: Double
  var lean: Double = 0
  var head: Double = 0
  var nod: Double = 0
  var blink: Bool = false
  var quiet: Bool = false

  func joint(_ dx: Double, _ dy: Double) -> Point {
    let p = Point(x: dx, y: dy).turned(lean)
    return base.offset(facing * p.x * unit, p.y * unit)
  }
  var expression: Int { (quiet ? 2 : 0) + (blink ? 1 : 0) }
}

struct FoxAction {
  var body: BakerPose
  var paw: Point
  var farPaw: Point
  var tail: Double
  var wave: Double = 0
  var gripAngle: Double = 0
  var pinch: Double = 0
  var tool: Double = 0
  var fore: Double = 0
  static let length: Double = 104
  var tip: Point {
    paw.offset(
      cos(gripAngle) * body.facing * body.unit * Self.length,
      sin(gripAngle) * body.unit * Self.length)
  }
}

struct RabbitAction {
  var body: BakerPose
  var near: Point
  var far: Point
  var wave: Double = 0
  var wristSwing: Double = 0
  /// The elbow follows the lift, but the shoulder end of the puff sleeve
  /// must stay on the apron even when the paw swings outwards.
  var waveElbow: Point {
    body.joint(71 + 15 * ease((wave - 0.24) / 0.57), -129 - 12 * wave)
  }
  var bag: Point?
  var bagAngle: Double = 0
  var bagLift: Double = 1
  var closed = false
  var loaf: Point?
  var coin: Point?
}

extension CounterLayout {
  var offerSpot: Point { bunnyBase.offset(18 + 130 * bunnyScale, 10 - 93 * bunnyScale) }
  var coinSpot: Point { bunnyBase.offset(138 * bunnyScale, -199 * bunnyScale) }

  /// The same phase is sampled at any elapsed second, with no frame counters.
  /// A brief delay between changes of weight, chin and tail keeps the motion soft.
  func fox(at t: Double, order: Order?, after: Double?, reply: Double?, calm: Bool) -> FoxAction {
    let s = foxScale
    let elapsed = order.map { t - $0.start } ?? -1000
    let remaining = order.map { $0.delivery - t } ?? -1
    let breath = calm ? 0 : (sin(t * 1.88) + 0.20 * sin(t * 3.76 - 0.4))
    let weight = calm ? 0 : sin(t * 0.86 + 0.2)
    let hello = reply ?? -10
    let goodbye = after ?? -10
    let wave = max(
      dusk ? bellCurve(hello, 0, 0.37, 1.23, 1.66) : 0,
      bellCurve(goodbye, 0, 0.38, 1.45, 2.12))
    let ready = bellCurve(elapsed, 0, 0.46, 0.89, 1.24)
    let wiggle = calm ? 0 : sin((hello > -1 ? hello : goodbye) * 11.2)
    let blinks = t.truncatingRemainder(dividingBy: 4.15)
    var body = BakerPose(base: foxBase.offset(0, -1.85 * breath), unit: s, facing: sign)
    body.lean = 0.014 * weight + 0.018 * wave
    body.head = 0.027 * weight + 0.012 * breath - 0.064 * wave + 0.064 * ready
    body.nod = 4.1 * ready
    body.blink =
      (3.974...4.148).contains(blinks) || wave > 0.80 || (1.37...1.57).contains(remaining)
    body.quiet = wave < 0.2 && ready < 0.12 && (calm || sin(0.87 * t - 1.3) < 0.28)
    let home = body.joint(-76 + weight * 4, -47 + breath * 2)
    let far = body.joint(100, -53).toward(
      body.joint(150 + wiggle * 10, -206 + wiggle * 6), fraction: wave)
    var action = FoxAction(
      body: body, paw: home, farPaw: far,
      tail: calm ? 0 : -0.025 + 0.226 * sin(t * 1.48 - 0.6) + 0.045 * sin(t * 3.06) + 0.11 * wave)
    action.wave = wave
    guard let order, elapsed >= 1.18, remaining >= 4.76 else { return action }
    let index = order.items.count > 1 && t >= order.pickStart(1) ? 1 : 0
    let local = t - order.pickStart(index)
    let last = index + 1 == order.items.count
    let active = ease((elapsed - 1.18) / 0.82) * ease((remaining - 4.76) / 0.45)
    let kind = order.items[index]
    let at = bin(kind.rawValue)
    let reachAngle = kind == .pretzel ? 1.55 : (kind == .croissant ? 0.94 : 0.72)
    let reachX = kind == .pretzel ? -100.0 : (kind == .croissant ? -28 : 23)
    let down = at.offset(0, -21)
    let tray = trayBase.offset(-39 * sign, -25)
    let finishAngle = 0.405
    func wrist(_ point: Point, _ radians: Double) -> Point {
      point.offset(
        -sign * s * FoxAction.length * cos(radians), -s * FoxAction.length * sin(radians))
    }
    let low = wrist(down, reachAngle)
    let out = wrist(tray, finishAngle)
    let lowBase = Point(x: low.x - reachX * sign * s, y: foxBase.y - 2)
    let outBase = Point(x: out.x - 37 * sign * s, y: foxBase.y - 3)
    let lower = ease(local / 0.95)
    let lift = ease((local - 0.95) / 1.05)
    let back = ease((local - 2) / (last ? 0.95 : 0.50))
    let carry = sin(.pi * lift)
    let reach = lower * (1 - back)
    let collected = body.base.offset(-sign * 31 * s, -94 * s)
    let root = body.base.toward(lowBase, fraction: lower).toward(outBase, fraction: lift)
      .toward(body.base, fraction: back).offset(0, -4 * carry)
    var position = collected.toward(low, fraction: lower)
      .toward(out, fraction: lift).toward(collected, fraction: back)
    position.y -= s * (31 * carry + 14 * sin(.pi * back))
    let readyAngle = 0.68
    let angle = readyAngle + (reachAngle - readyAngle) * lower
    let rolling = angle + (finishAngle - angle) * lift - 0.68 * carry
    action.gripAngle = rolling + (readyAngle - rolling) * back + (1 - active) * 0.7
    action.pinch = bellCurve(local, 0.76, 0.95, 1.97, 2.14)
    action.paw = home.toward(position, fraction: active)
    action.tool = ease((elapsed - 1.19) / 0.29) * ease((remaining - 4.82) / 0.23)
    action.fore = bellCurve(local, 0.51, 0.85, 2.04, last ? 2.75 : 2.5)
    action.body = BakerPose(
      base: root, unit: s, facing: sign,
      lean: body.lean * (1 - reach) + reach * (0.065 + 0.055 * lift),
      head: body.head * (1 - reach) + reach * (0.228 - 0.171 * carry - 0.095 * lift),
      nod: 4 * ready + reach * (11 - 7 * carry), blink: body.blink && reach < 0.1,
      quiet: reach > 0.77 && lift < 0.39)
    action.farPaw = action.body.joint(100 + 10 * reach, -53 - 5 * reach)
    action.tail -= calm ? 0 : 0.10 * reach * cos(.pi * lift)
    return action
  }

  func rabbit(at t: Double, order: Order?, after: Double?, reply: Double?, calm: Bool)
    -> RabbitAction
  {
    let s = bunnyScale
    let since = order.map { t - $0.start } ?? -1000
    let left = order.map { $0.delivery - t } ?? -10
    let breath = calm ? 0 : sin(t * 1.76 + 0.81) + 0.16 * sin(t * 3.52)
    let tilt = calm ? 0 : 0.034 * sin(t * 1.27 + 1.3) + 0.019 * cos(t * 1.86)
    let hello = dusk ? -10 : (reply ?? -10)
    // At dusk the bakers face into the same gap. Let the fox lower his paw
    // before the rabbit reaches out. Both gestures finish during the exit.
    let bye = (after ?? -10) - (dusk ? 1.5 : 0)
    let wave = max(
      bellCurve(hello, 0, 0.52, 1.12, 1.66),
      bellCurve(since, -0.48, 0.06, 0.74, 1.38),
      bellCurve(bye, 0.08, 0.62, 1.33, 2.02))
    let wavePhase = hello >= 0 ? hello : (bye < 3 && bye >= 0 ? bye : since + 0.48)
    let wiggle = calm ? 0 : sin(11 * wavePhase)
    let listen = calm ? 0 : bellCurve(t.truncatingRemainder(dividingBy: 9.3), 5.7, 6.64, 7.32, 8.48)
    let talk = bellCurve(since, 0.77, 1.55, 2.2, 2.82) * ease((left - 5.7) / 0.44)
    let chatting = ease((since + 0.6) / 0.50) * ease((left - 5.19) / 0.57)
    let giveSpace =
      order?.items.indices.map { index in
        bellCurve(since - 2 - 2.5 * Double(index), 0.37, 1.48, 2.05, 3.06)
      }.max() ?? 0
    let attend = bellCurve(left, 1.05, 2.43, 4.24, 5.39)
    let forward = bellCurve(left, 0.0, 0.33, 0.54, 0.95)
    let leaning = bellCurve(left, 1.16, 1.4, 1.82, 2.16)
    let x = sign * (dusk ? 61 : 84) * giveSpace + forward * 14 + leaning * 8
    var body = BakerPose(
      base: bunnyBase.offset(x, -1.68 * breath - 3.1 * giveSpace + forward * 4), unit: s, facing: 1)
    body.lean =
      0.009 * breath + 0.038 * wave + 0.072 * forward + sign * 0.043 * giveSpace + 0.034 * leaning
    body.nod = 11 * attend + 3 * wave + talk * (2 - 2 * cos(7 * since))
    body.head =
      tilt - 0.056 * wave - 0.117 * listen + 0.204 * attend + 0.045 * forward
      + (calm ? 0 : 0.058 * chatting * cos(5.3 * since))
    let blinking = t.truncatingRemainder(dividingBy: 5.83)
    body.blink = (5.63...5.80).contains(blinking) || (0.47...0.74).contains(left)
    body.quiet =
      wave < 0.15
      && (chatting > 0.2
        ? sin(7 * since + 0.42) < (-0.31) : listen > 0.53 || (calm || cos(0.91 * t) > 0.45))
    let near = body.joint(
      -40 + listen * 21, -63 - 48 * talk + breath * 1.5 + (calm ? 0 : 5 * talk * sin(8 * since)))
    // Lift clear of the counter bell, then swing out around the floppy ear.
    // Keep the wrist away from the shoulder when folding back into conversation.
    let sweep = ease(wave / 0.72)
    let restX = 94 - 13 * listen + 18 * talk
    let restY = -64 - 36 * talk - 2 * breath
    let far = body.joint(
      restX + (174 - restX) * sweep + 11 * wiggle * wave,
      restY + (-210 + 10 * wiggle - restY) * wave)
    var action = RabbitAction(body: body, near: near, far: far, wave: wave, wristSwing: wiggle)
    guard let order, 0...5.12 ~= left else { return action }
    let bag = bunnyBase.offset(dusk ? 59 : 51, dusk ? -33 : -41)
    let opening = ease((4.81 - left) / 0.67)
    let offer = ease((0.95 - left) / 0.62)
    let fold = bellCurve(left, 2.20, 2.42, 2.64, 2.93)
    let pack = order.delivery - order.pack
    let release = ease((0.33 - left) / 0.33)
    let ready = bag.offset(-12 * (1 - opening), 24 * (1 - opening) - 4 * fold)
    let spot = ready.toward(offerSpot, fraction: offer).offset(0, -20 * sin(.pi * offer))
    action.closed = left < 2.5
    action.bag = left > 0.33 && left < 4.81 ? spot : nil
    action.bagLift = opening
    action.bagAngle = -0.10 * (1 - opening) - 0.075 * sin(.pi * offer)
    let farHold = spot.offset(36, -16 + 18 * offer)
    let coinGrip = coinSpot.offset(-3, 18)
    let payment = ease((2.11 - left) / 0.43) * ease((left - 1.0) / 0.45)
    let farPoint = farHold.toward(coinGrip, fraction: payment)
    action.far = far.toward(farPoint, fraction: ease((5.12 - left) / 0.79) * (1 - release))
    if t >= order.paid && left > 1.02 {
      action.coin = action.far.offset(3, -18 * payment)
    }
    let from = trayBase.offset(0, -15)
    let handAtTray = from.offset(-19, -8)
    let take = ease((4.41 - left) / 0.56)
    let lift = ease((pack + 0.8 - left) / 0.52)
    let insert = ease((pack + 0.28 - left) / 0.28)
    let mouth = bag.offset(5, -30)
    let over = mouth.offset(-1, -32)
    let loaf = from.toward(over, fraction: lift).offset(
      -10 * sin(.pi * lift), -12 * sin(.pi * lift)
    )
    .toward(mouth.offset(0, 22), fraction: insert)
    if left <= pack + 0.8 && t < order.pack { action.loaf = loaf }
    let pick = handAtTray.toward(loaf.offset(-16, -5), fraction: lift)
    let press = spot.offset(-28, -21 - 13 * fold + 28 * offer)
    let hold = pick.toward(press, fraction: ease((pack - left) / 0.28))
    let takeHand = near.toward(spot.offset(-28, -10), fraction: ease((5.12 - left) / 0.64))
    action.near = takeHand.toward(hold, fraction: take).toward(near, fraction: release)
    return action
  }
}
