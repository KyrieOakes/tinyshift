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

  init(_ who: Guest, from: Mark, to: Mark, pace: Double = 1) {
    self.from = from
    self.to = to
    let stride: Double
    let cadence: Double
    switch who {
    case .bear: (stride, cadence, lift, roll) = (87, 0.405, 24, 0.021)
    case .duck: (stride, cadence, lift, roll) = (72, 0.31, 23, 0.049)
    case .raccoon: (stride, cadence, lift, roll) = (92, 0.37, 26, 0.024)
    case .hedgehog: (stride, cadence, lift, roll) = (80, 0.355, 22, 0.032)
    }
    let distance = hypot(from.point.x - to.point.x, from.point.y - to.point.y)
    let average = (from.scale + to.scale) * 0.5
    self.steps = max(2, Int((distance / (stride * average)).rounded()))
    self.stepSeconds = cadence / pace
  }

  func mark(at position: Double) -> Mark {
    let f = min(1, max(0, position / Double(steps)))
    // Small steps in the distance, larger on approach. Integrate a linear size ramp.
    let d = f * (2 * from.scale + (to.scale - from.scale) * f) / (from.scale + to.scale)
    return from.toward(to, d)
  }

  private func plant(_ side: Int, _ index: Int) -> Point {
    let pos = max(0, min(steps, index))
    let m = mark(at: Double(pos))
    let width = pos == 0 || pos == steps ? 29.0 : 4.0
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

/// Every visible customer owns exactly one order. Arrival and exit are part of the same trip.
/// No extra "crowd" is attached to a phase change. The next trip may start while a customer
/// pays, and the two keep their identities as they pass each other.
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

  init(plan: MarketPlan, index: Int, market: Market, trial: Bool = false) {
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
    if trial {
      stepUp = item.start - 0.75 - approach.duration
      entry = stepUp - 1.0 - entrance.duration
    } else {
      let previous = index == 0 ? 0 : plan.orders[index - 1].delivery
      let gap = item.delivery - previous
      let kind = item.items.first?.rawValue ?? 0
      let variety = (index * 13 + who.rawValue * 5 + kind * 7) % 17
      // Vary when a customer comes to browse, not whether they survive a phase boundary.
      // No one can be waiting past closing. Keep the last shopper alone for the finale.
      let queues =
        index > 0 && index + 1 < plan.orders.count && gap <= 60 && (index == 1 || variety < 5)
      let waiting = item.start - 5.5 - Double(variety % 8)
      let near = max(previous + 0.85, min(waiting, item.start - 0.35 - approach.duration))
      stepUp = near
      let arrival =
        index == 0
        ? -1.65
        : queues
          ? previous - 12.0 - Double(variety % 5)
          : near - entrance.duration - (6 + Double(variety))
      entry = min(arrival, near - entrance.duration - 0.1)
    }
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
      let phase = (t - atLine + Double(order.guest.rawValue) * 0.67).truncatingRemainder(
        dividingBy: 7.65)
      return !calm && (2.1..<4.5).contains(phase) && stepUp - t > 0.36 ? .path : .forward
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
