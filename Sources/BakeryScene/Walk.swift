import Foundation
import TinyShiftCore

/// The frame, curb and foot contacts all live in the same stage coordinate system.
/// A walk is sampled by absolute time. It survives scrubbing, missed frames and sleep.
struct Walk {
  struct Mark {
    let point: Point
    let scale: Double
    func toward(_ other: Mark, _ u: Double) -> Mark {
      Mark(point: point.toward(other.point, fraction: u), scale: scale + (other.scale - scale) * u)
    }
  }
  struct Foot {
    var ground: Point
    var height: Double = 0
    var pose: Int = 0
  }
  struct Sample {
    let mark: Mark
    let feet: [Foot]
    let rise: Double
    let lean: Double
    let swing: Double
  }

  let from: Mark
  let to: Mark
  let steps: Int
  let stepSeconds: Double
  let lift: Double
  let roll: Double
  var duration: Double { Double(steps + 1) * stepSeconds }

  /// The paving under each foot follows the same path as the hips, even on the bridge.
  let ground: (_ point: Point, _ progress: Double) -> Point

  init(_ who: Guest, from: Mark, to: Mark, pace: Double = 1) {
    let gait: (stride: Double, cadence: Double, lift: Double, roll: Double)
    switch who {
    case .bear: gait = (87, 0.405, 24, 0.021)
    case .duck: gait = (72, 0.31, 23, 0.049)
    case .raccoon: gait = (92, 0.37, 26, 0.024)
    case .hedgehog: gait = (80, 0.355, 22, 0.032)
    }
    self.init(
      from: from, to: to, stride: gait.stride, cadence: gait.cadence / pace,
      lift: gait.lift, roll: gait.roll)
  }

  static func distance(from: Mark, to: Mark) -> Double {
    let length = hypot(from.point.x - to.point.x, from.point.y - to.point.y)
    return length / (0.5 * (from.scale + to.scale))
  }

  init(
    from: Mark, to: Mark, stride: Double, cadence: Double, lift: Double, roll: Double,
    duration: Double? = nil, ground: @escaping (Point, Double) -> Point = { point, _ in point }
  ) {
    self.from = from
    self.to = to
    self.lift = lift
    self.roll = roll
    self.ground = ground
    self.steps = max(2, Int((Self.distance(from: from, to: to) / stride).rounded()))
    if let duration {
      self.stepSeconds = duration / Double(steps + 1)
    } else {
      self.stepSeconds = cadence
    }
  }

  func mark(at position: Double) -> Mark {
    let f = min(1, max(0, position / Double(steps)))
    // Small steps in the distance, larger on approach. Integrate a linear size ramp.
    let d = f * (2 * from.scale + (to.scale - from.scale) * f) / (from.scale + to.scale)
    let mark = from.toward(to, d)
    return Mark(point: ground(mark.point, d), scale: mark.scale)
  }

  private func plant(_ side: Int, _ index: Int) -> Point {
    let pos = max(0, min(steps, index))
    let m = mark(at: Double(pos))
    let width = (pos == 0 || pos == steps ? 29.0 : 4.0) * (to.point.x > from.point.x ? -1 : 1)
    let sideSign: Double = side == 0 ? -1 : 1
    return m.point.offset(width * sideSign * m.scale, (side == 0 ? -6 : 0) * m.scale)
  }

  func sample(_ seconds: Double, calm: Bool = false) -> Sample {
    let elapsed = min(max(seconds, 0), duration)
    let raw = elapsed / stepSeconds
    let k = min(steps, Int(raw))
    let t = min(1, raw - Double(k))
    let moving = k % 2
    let support = 1 - moving
    let center: Double
    if k == 0 {
      center = t * t * 0.5
    } else if k == steps {
      center = Double(steps) - (1 - t) * (1 - t) * 0.5
    } else {
      center = Double(k) + t - 0.5
    }
    let mark = mark(at: center)
    let empty = Foot(ground: mark.point)
    var feet = [empty, empty]
    let start = plant(moving, k - 1)
    let end = plant(moving, k + 1)
    let contact = plant(support, k)
    let u = ease((t - 0.07) / 0.84)
    let height = lift * pow(sin(.pi * t), 2) * mark.scale
    let pose = t > 0.12 && t < 0.44 ? 1 : t >= 0.49 && t < 0.82 ? 2 : 0
    feet[moving] = Foot(ground: start.toward(end, fraction: u), height: height, pose: pose)
    feet[support] = Foot(ground: contact)
    let sway = sin(.pi * raw)
    let softness = calm ? 0.2 : 1.0
    // Arms counterbalance the advancing foot. Ease to rest at both ends.
    let transition = min(ease(raw), ease(Double(steps + 1) - raw))
    let swing = -cos(.pi * (raw - 0.075)) * transition * softness
    let buoyancy = (1 - cos(2 * .pi * raw)) * 3.3 * mark.scale
    return Sample(
      mark: mark, feet: feet, rise: buoyancy * softness, lean: sway * roll * softness, swing: swing)
  }
}

/// Work backwards from service so even a single-customer shift has a short,
/// purposeful visit. The street has its own pedestrians who never join this line.
struct Visit {
  enum Leg { case entering, browsing, steppingUp, counter, carrying }
  let index: Int
  let order: Order
  let entrance: Walk
  let approach: Walk
  let exit: Walk
  let entry: Double
  let stepUp: Double
  var atLine: Double { entry + entrance.duration }
  var atCounter: Double { stepUp + approach.duration }
  var depart: Double { order.delivery + 0.52 }
  var gone: Double { depart + exit.duration }

  init(plan: MarketPlan, index: Int, market: Market) {
    let item = plan.orders[index]
    self.order = item
    self.index = index
    let who = item.guest
    let dusk = market == .evening
    let x = dusk ? 530.0 : 916.0
    let y = dusk ? 1034.0 : 770.0
    let position: Point
    let size: Double
    switch who {
    case .bear:
      position = Point(x: x, y: y)
      size = 0.96
    case .duck:
      position = Point(x: x - 29, y: y - 33)
      size = 0.76
    case .raccoon:
      position = Point(x: x - 12, y: y - 5)
      size = 0.84
    case .hedgehog:
      position = Point(x: x - 13, y: y - 12)
      size = 0.88
    }
    let checkout = Walk.Mark(point: position, scale: size * (dusk ? 1.36 : 1))
    let start = Walk.Mark(
      point: Point(x: 1840, y: dusk ? 883 : 696), scale: size * (dusk ? 0.92 : 0.74))
    let line = Walk.Mark(
      point: Point(x: dusk ? 837 : 1116, y: dusk ? 958 : 748),
      scale: size * (dusk ? 1.15 : 0.91))
    let end = Walk.Mark(
      point: Point(x: -310, y: dusk ? 1150 : 1296), scale: size * (dusk ? 1.53 : 1.54))
    entrance = Walk(who, from: start, to: line)
    approach = Walk(who, from: line, to: checkout, pace: 0.88)
    exit = Walk(who, from: checkout, to: end, pace: 1.06)
    // No opening exception. A one-minute shift is both the first and the last sale.
    // A double order already starts 2.5 seconds earlier, so it gets the same visit rhythm.
    let variety = (index * 13 + who.rawValue * 5 + (item.items.first?.rawValue ?? 0) * 7) % 17
    let bookend = index == 0 || index + 1 == plan.orders.count
    let greeting = bookend ? 0.75 : 0.68 + Double(variety % 5) * 0.08
    let choosing = bookend ? 1.0 : 0.64 + Double(variety % 7) * 0.13
    stepUp = item.start - greeting - approach.duration
    entry = stepUp - choosing - entrance.duration
  }

  /// The head is independent of the foot cycle. Only a customer standing at
  /// the counter looks up. On departure the customer checks the bag, then
  /// looks forward again, without ever tipping the muzzle skyward while walking.
  enum Gaze { case path, forward, greeting, seller }

  func gaze(during leg: Leg, at t: Double, calm: Bool = false) -> Gaze {
    switch leg {
    case .entering:
      let f = (t - entry) / entrance.duration
      if !calm && (0.49..<0.75).contains(f) { return .path }
      return .forward
    case .browsing:
      let f = (t - atLine) / (stepUp - atLine)
      return !calm && (0.14..<0.70).contains(f) ? .path : .forward
    case .steppingUp:
      return .forward
    case .counter:
      return t < atCounter + 0.34 ? .greeting : .seller
    case .carrying:
      if t < depart - 0.27 { return .seller }
      if !calm && t > depart + 0.25 && t < depart + 1.5 { return .path }
      return .forward
    }
  }

  func leg(at t: Double) -> Leg? {
    guard t >= entry && t < gone else { return nil }
    if t < atLine { return .entering }
    if t < stepUp { return .browsing }
    if t < atCounter { return .steppingUp }
    if t < order.delivery { return .counter }
    return .carrying
  }
}
