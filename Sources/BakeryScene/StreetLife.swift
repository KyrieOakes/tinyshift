import Foundation
import TinyShiftCore

/// Neighbors never become buyers. Their short routes continue across order boundaries.
enum Neighbor: Int, CaseIterable {
  case lamb, kitten, squirrel, panda, fawn, corgi, chinchilla, penguin

  var gait: (size: Double, stride: Double, cadence: Double, lift: Double, roll: Double) {
    switch self {
    case .lamb: return (0.96, 76, 0.386, 25, 0.030)
    case .kitten: return (0.91, 82, 0.350, 24, 0.024)
    case .squirrel: return (0.89, 81, 0.330, 29, 0.036)
    case .panda: return (1.02, 78, 0.420, 23, 0.044)
    case .fawn: return (1.04, 88, 0.392, 27, 0.023)
    case .corgi: return (0.98, 84, 0.345, 23, 0.029)
    case .chinchilla: return (0.84, 77, 0.340, 25, 0.038)
    case .penguin: return (0.83, 67, 0.296, 21, 0.062)
    }
  }
}

struct Crossing {
  enum Lane: CaseIterable { case far, near }
  let neighbor: Neighbor
  let lane: Lane
  let start: Double
  let walk: Walk
  let waves: Bool
  var end: Double { start + walk.duration }
  var rightward: Bool { walk.to.point.x > walk.from.point.x }
  var waveStart: Double { start + (rightward ? 0.34 : 0.51) * walk.duration }

  func waving(at time: Double) -> Double {
    guard waves else { return 0 }
    let u = time - waveStart
    return ease(u / 0.34) * ease((1.28 - u) / 0.36)
  }

  func receivesReply(at time: Double) -> Bool {
    waves && !rightward && (0.31..<1.38).contains(time - waveStart)
  }

  init(
    _ who: Neighbor, market: Market, lane: Lane, rightward: Bool, start: Double,
    duration: Double, drift: Double, waves: Bool = false
  ) {
    self.neighbor = who
    self.lane = lane
    self.start = start
    self.waves = waves
    let gait = who.gait
    func spot(_ x: Double, _ y: Double, _ scale: Double) -> Walk.Mark {
      Walk.Mark(point: Point(x: x, y: y + drift), scale: scale * gait.size)
    }
    let left: Walk.Mark
    let right: Walk.Mark
    let ground: (Point, Double) -> Point
    switch (market, lane) {
    case (.spring, .near):
      left = spot(661, 564, 0.365)
      right = spot(1760, 825, 0.71)
      ground = { p, u in p.offset(0, -17 * sin(.pi * u)) }
    case (.spring, .far):
      left = spot(731, 524, 0.284)
      right = spot(1250, 410, 0.135)
      ground = { p, u in p.offset(0, -12 * sin(.pi * u)) }
    case (.evening, .near):
      left = spot(704, 819, 0.29)
      right = spot(1758, 996, 0.70)
      ground = { p, u in p.offset(0, -9 * sin(.pi * u)) }
    case (.evening, .far):
      // The cobbles rise under the feet on the stone bridge. The parapet and
      // individual lights will be painted in front of the travelers.
      left = spot(869, 771, 0.22)
      right = spot(1664, 731, 0.151)
      ground = { p, _ in
        let rise = max(0, 1 - pow((p.x - 1415) / 202, 2))
        return p.offset(0, -57 * rise)
      }
    }
    let from = rightward ? left : right
    let to = rightward ? right : left
    // A shorter friend takes more steps. Adjust the stride a little to keep
    // the cadence comfortable even when a pair shares a path.
    let pace = Walk.distance(from: from, to: to) / duration
    let stride = 0.58 * gait.stride + 0.42 * pace * gait.cadence
    walk = Walk(
      from: from, to: to, stride: stride, cadence: gait.cadence, lift: gait.lift,
      roll: gait.roll, duration: duration, ground: ground)
  }
}

/// Plan once, look up only the trips that intersect this short time bucket.
/// No timers, animation callbacks, new random numbers or whole-session scans per frame.
struct StreetLife {
  private static let bucket: Double = 12
  private let slots: [[Crossing]]
  private let origin: Double

  init(plan: MarketPlan, market: Market) {
    let start = plan.batchStart
    origin = start
    let length = plan.duration - start
    var buckets = Array(repeating: [Crossing](), count: Int(length / Self.bucket) + 1)
    var random = BakeryRandom(seed: (plan.seed ?? 71) ^ 0xbd16_e5cd_dac4_c139)
    // Leave the near path to an approaching buyer. Split the free time into
    // slightly uneven outings so that no one needs to wait or get cut short.
    var outings = [(lane: Crossing.Lane, start: Double, span: Double)]()
    func fill(
      _ lane: Crossing.Lane, from first: Double, through limit: Double, every period: Double
    ) {
      let groups = max(1, Int(((limit - first) / period).rounded()))
      let spacing = (limit - first) / Double(groups)
      var cursor = first
      for i in 1...groups {
        let edge =
          i == groups
          ? limit : first + Double(i) * spacing + (random.unit() - 0.5) * 1.48
        // While the last walker vanishes behind the corner or the trees, the
        // next can already be approaching from outside the visible pavement.
        let overlap = lane == .near ? 1.85 : market == .spring ? 5.4 : 7.2
        let tail = i == groups ? -0.25 : overlap * (0.89 + random.unit() * 0.18)
        outings.append((lane, cursor, edge - cursor + tail))
        cursor = edge
      }
    }
    let refill = start + MarketPlan.farewell
    var opening = start == 0 ? -5.45 : refill
    for i in plan.orders.indices {
      let visit = Visit(plan: plan, index: i, market: market)
      fill(.near, from: opening, through: visit.entry, every: 13.5)
      opening = visit.order.delivery
    }
    fill(
      .far, from: start == 0 ? -7.5 : refill, through: plan.duration + 1.2,
      every: market == .spring ? 16 : 23)

    var lineup = Neighbor.allCases.shuffled(using: &random)
    var lastExit = Dictionary(uniqueKeysWithValues: Neighbor.allCases.map { ($0, -100.0) })
    var direction = random.unit() < 0.5
    var nearCount = 0
    func choose(at t: Double) -> Neighbor? {
      // Reserve a place only at departure. Never remove someone already on screen.
      guard lastExit.values.filter({ $0 > t }).count < 6 else { return nil }
      if lineup.isEmpty { lineup = Neighbor.allCases.shuffled(using: &random) }
      if let index = lineup.firstIndex(where: { lastExit[$0]! + 3 <= t }) {
        return lineup.remove(at: index)
      }
      return Neighbor.allCases.filter { lastExit[$0]! + 3 <= t }
        .min { lastExit[$0]! < lastExit[$1]! }
    }
    func remember(_ person: Crossing) {
      lastExit[person.neighbor] = person.end
      let first = max(0, Int((person.start - start) / Self.bucket))
      let last = min(buckets.count - 1, Int((person.end - start) / Self.bucket))
      for bucket in first...last { buckets[bucket].append(person) }
    }

    var departures = [
      (lane: Crossing.Lane, time: Double, duration: Double, right: Bool, drift: Double, wave: Bool)
    ]()
    for outing in outings.sorted(by: { $0.start < $1.start }) {
      let close = outing.lane == .near
      let forward = close ? direction : random.unit() < 0.5
      // Groups share a walking pace, not a pose. Stagger starts and depth to leave
      // breathing room around each face. The last walker still clears the lane.
      let draw = random.unit()
      let count =
        close
        ? (nearCount == 0 || draw < 0.62 ? 3 : draw < 0.96 ? 2 : 1)
        : (draw < 0.82 ? 3 : 2)
      var delays = [0.0]
      for _ in 1..<count {
        let spacing = (close ? 0.105 : 0.148) + random.unit() * (close ? 0.027 : 0.048)
        delays.append(delays.last! + outing.span * spacing)
      }
      let duration = outing.span - delays.last!
      let drift = (random.unit() - 0.5) * (close ? 18 : 7)
      let hello = close && !forward && (nearCount < 2 || random.unit() < 0.63)
      for (index, delay) in delays.enumerated() {
        let depth = index == 0 ? 0 : (index == 1 ? -1.0 : 0.6)
        let offset = depth * (close ? 11 + 6 * random.unit() : 3 + 3 * random.unit())
        let wave = index == 0 ? hello : close && forward && index == count - 1
        departures.append(
          (outing.lane, outing.start + delay, duration, forward, drift + offset, wave))
      }
      if close {
        if random.unit() < 0.80 || nearCount == 0 { direction.toggle() }
        nearCount += 1
      }
    }
    for trip in departures.sorted(by: { $0.time < $1.time }) {
      guard let friend = choose(at: trip.time) else { continue }
      remember(
        Crossing(
          friend, market: market, lane: trip.lane, rightward: trip.right,
          start: trip.time, duration: trip.duration, drift: trip.drift, waves: trip.wave))
    }
    slots = buckets
  }

  func active(at time: Double) -> [Crossing] {
    let local = time - origin
    guard local >= 0, local < Double(slots.count) * Self.bucket else { return [] }
    return slots[Int(local / Self.bucket)].filter { time >= $0.start && time < $0.end }
  }
}

extension MarketScene {
  func streetLife() {
    guard let people = neighbors?.active(at: time), !people.isEmpty else { return }
    replying = people.contains { $0.receivesReply(at: time) }
    if let hello = people.first(where: {
      $0.waves && !$0.rightward && (0.12..<1.79).contains(time - $0.waveStart)
    }) {
      answering = time - hello.waveStart - 0.12
    }
    func cover(_ piece: SceneryPiece) { stamp(piece.cell, piece.center) }
    // Draw each depth plane once. A companion a few paces farther down the road
    // may be either in front or behind, depending on the direction of travel.
    for lane in Crossing.Lane.allCases {
      let passers = people.filter { $0.lane == lane }.map { person in
        (person, person.walk.sample(time - person.start))
      }.sorted { $0.1.mark.point.y < $1.1.mark.point.y }
      guard !passers.isEmpty else { continue }
      for (person, step) in passers { stroll(person, step) }
      if lane == .far {
        cover(dusk ? art.bridge : art.trees)
      } else if !dusk {
        stamp(art.flowers, Point(x: 1292, y: 695), width: 586, height: 594)
      }
    }
    cover(dusk ? art.eveningCorner : art.springCorner)
  }

  private func stroll(_ person: Crossing, _ step: Walk.Sample) {
    let who = person.neighbor
    let index = who.rawValue
    let sheet = index < 4 ? "Strollers" : "Neighbors"
    let offset = index % 4 * 3
    let far = person.lane == .far
    let body = art.get(sheet, offset, distant: far)
    let sleeve = art.get(sheet, offset + 1, distant: far)
    let shoe = art.get(sheet, offset + 2, distant: far)
    let point = step.mark.point
    let unit = step.mark.scale
    let right = person.rightward
    let facing = right ? -1.0 : 1.0
    let torsoSize = 0.84 * unit
    let hip = point.offset(0, -51 * unit - step.rise)
    let angle = step.lean - (who == .panda || who == .corgi ? 0.048 : 0.016)
    func part(_ cell: Cell, at p: Point, _ scale: Double, _ turn: Double) {
      stamp(cell, p, scale: scale, angle: facing * turn, mirror: right, lane: person.lane)
    }
    shadow(point, 237 * unit, 40 * unit, far ? 0.44 : 0.62)
    for foot in step.feet {
      if !far {
        let weight = 1 - min(1, foot.height / (25 * unit))
        shadow(foot.ground, 90 * unit, 21 * unit, 0.30 + 0.46 * weight)
      }
      let pitch = foot.pose == 1 ? -0.29 : foot.pose == 2 ? 0.247 : 0
      part(shoe, at: foot.ground.offset(0, -foot.height), 0.353 * unit, pitch)
    }

    // The two pivots are measured on the actual coat seam. The sleeve rotates
    // around that point in the torso's coordinate system, including on the mirrored walk.
    let shoulder = body.tip!
    func socket(_ x: Double) -> Point {
      let dx = x * cos(angle) - shoulder.y * sin(angle)
      let dy = x * sin(angle) + shoulder.y * cos(angle)
      return hip.offset(dx * torsoSize * facing, dy * torsoSize)
    }
    let swing = step.swing * (who == .penguin ? 0.61 : 0.46)
    let fold = 0.50 * unit
    part(sleeve, at: socket(-shoulder.x * 1.15), fold * 0.93, 0.16 - swing + angle)
    part(body, at: hip, torsoSize, angle)
    var turn = -0.07 + swing + angle
    if person.waves {
      let lift = person.waving(at: time)
      turn += (1.39 + 0.18 * sin((time - person.waveStart) * 11) - turn) * lift
    }
    part(sleeve, at: socket(shoulder.x), fold, turn)
  }
}
