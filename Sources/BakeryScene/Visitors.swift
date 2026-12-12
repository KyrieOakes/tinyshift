import Foundation
import TinyShiftCore

extension MarketScene {
  /// Paint the person farther up the path first. A customer's presence is entirely
  /// determined by their own route, never by the current transaction state.
  func visitors() {
    let t = time
    var atFlowers = false
    for visit in visits.reversed() {
      guard let leg = visit.leg(at: t) else { continue }
      if leg == .entering || leg == .browsing || leg == .steppingUp { atFlowers = true }
      let guest = visit.order.guest
      let gaze = visit.gaze(during: leg, at: t, calm: reducedMotion)
      switch leg {
      case .entering:
        walk(guest, visit.entrance.sample(t - visit.entry, calm: reducedMotion), gaze: gaze)
      case .browsing:
        let choice = (t - visit.atLine) / (visit.stepUp - visit.atLine)
        let motion = reducedMotion ? 0 : sin(.pi * choice)
        let still = Walk.Sample(
          mark: visit.entrance.to,
          feet: visit.entrance.sample(visit.entrance.duration).feet,
          rise: -motion * 3.5, lean: -motion * 0.028, swing: motion * 0.15)
        walk(guest, still, gaze: gaze)
      case .steppingUp:
        walk(guest, visit.approach.sample(t - visit.stepUp, calm: reducedMotion), gaze: gaze)
      case .carrying where gaze != .seller:
        walk(
          guest, visit.exit.sample(t - visit.depart, calm: reducedMotion), carrying: true,
          gaze: gaze)
      case .counter, .carrying:
        let pose = CounterGesture(visit, at: t, calm: reducedMotion)
        let planted = visit.approach.sample(visit.approach.duration)
        let still = Walk.Sample(
          mark: planted.mark, feet: planted.feet, rise: pose.rise * planted.mark.scale,
          lean: pose.lean, swing: 0)
        walk(guest, still, gaze: gaze, gesture: pose)
      }
    }
    // A small holdout cut from the original plate puts the path behind the fountain and planters.
    if atFlowers && !dusk {
      stamp(art.flowers, Point(x: 1292, y: 695), width: 586, height: 594)
    }
    if !dusk && !reducedMotion { fountain() }
  }

  /// Service gestures rotate the same sleeves that swing on approach. The
  /// counter never changes the perspective, the waist pivot or either sole.
  private struct CounterGesture {
    let near: Double
    let far: Double
    let lean: Double
    let rise: Double
    let coin: Double?
    let bag: Double?
    let receive: Double
    let hold: Double

    init(_ visit: Visit, at time: Double, calm: Bool) {
      let order = visit.order
      let since = time - order.start
      let left = order.delivery - time
      let beforePayment = order.paid - time
      let settle = ease((time - visit.atCounter) / 0.40) * ease((left + 0.25) / 0.48)
      let reply = ease((since - 0.19) / 0.54) * ease((1.94 - since) / 0.68)
      let point = ease((since - 2.31) / 0.58) * ease((3.76 - since) / 0.55)
      let pay = ease((1.06 - beforePayment) / 0.63) * ease((beforePayment + 0.28) / 0.51)
      receive = ease((1.06 - left) / 0.65)
      hold = ease((0.09 - left) / 0.30)
      let phase = Double(order.guest.rawValue) * 1.3
      let breath = calm ? 0 : sin(2.08 * time + phase) * settle
      let nod = calm ? 0 : reply * sin(6 * since) * settle
      lean = 0.056 * settle + 0.007 * breath + 0.018 * nod
      rise = 1.6 * breath + 1.3 * nod
      let attention = calm ? 0 : 0.64 * reply + 0.37 * point + 0.035 * breath
      near = -0.07 + attention
      far = 0.15 + (calm ? 0 : 0.76 * reply + 1.23 * point) + pay * 1.96
      coin =
        beforePayment > 0 && beforePayment <= 0.85
        ? ease((0.32 - beforePayment) / 0.32) : nil
      bag = left <= 0.33 ? ease((0.33 - left) / 0.28) : nil
    }
  }

  private func walk(
    _ guest: Guest, _ step: Walk.Sample, carrying: Bool = false, gaze: Visit.Gaze = .forward,
    gesture: CounterGesture? = nil
  ) {
    let first = guest.rawValue * 3
    let base = step.mark
    let size = base.scale
    let hem: Double
    let footScale: Double
    switch guest {
    case .bear: (hem, footScale) = (48, 0.37)
    case .duck: (hem, footScale) = (39, 0.345)
    case .raccoon: (hem, footScale) = (55, 0.395)
    case .hedgehog: (hem, footScale) = (58, 0.383)
    }
    shadow(base.point, 238 * size, 41 * size, 0.59)
    for foot in step.feet {
      let weight = 1 - min(1, foot.height / (25 * size))
      shadow(foot.ground, 93 * size, 23 * size, 0.34 + 0.49 * weight)
    }
    for foot in step.feet {
      stamp(
        art.get("Footsteps", first + foot.pose), foot.ground.offset(0, -foot.height),
        scale: size * footScale, warm: true)
    }
    let center = base.point.offset(0, -hem * size - step.rise)
    if carrying {
      let sheet = gaze == .path ? "StreetGaze" : "Glance"
      stamp(
        art.get(sheet, first + 2), center,
        scale: size * levelScale(guest),
        angle: step.lean, warm: true)
    } else {
      upperBody(guest, step, center, gaze: gaze, gesture: gesture)
    }
  }

  private func levelScale(_ guest: Guest) -> Double {
    switch guest {
    case .bear: return 0.90
    case .duck: return 0.90
    case .raccoon: return 0.89
    case .hedgehog: return 0.87
    }
  }

  /// Both shoulders and the hips are measured on the individual animal.
  /// The far arm stays behind the body as the head changes direction.
  private func upperBody(
    _ guest: Guest, _ step: Walk.Sample, _ center: Point, gaze: Visit.Gaze, gesture: CounterGesture?
  ) {
    let first = guest.rawValue * 3
    let unit = step.mark.scale
    let arm: Double
    let shoulder: Point
    let arc: Double
    switch guest {
    case .bear: (arm, shoulder, arc) = (0.61, Point(x: 47, y: -103), 0.43)
    case .duck: (arm, shoulder, arc) = (0.435, Point(x: 49, y: -81), 0.54)
    case .raccoon: (arm, shoulder, arc) = (0.60, Point(x: 53, y: -96), 0.47)
    case .hedgehog: (arm, shoulder, arc) = (0.60, Point(x: 41, y: -97), 0.48)
    }
    func socket(_ x: Double) -> Point {
      let c = cos(step.lean)
      let s = sin(step.lean)
      return center.offset((x * c - shoulder.y * s) * unit, (x * s + shoulder.y * c) * unit)
    }
    let swing = step.swing * arc
    let sleeve = art.get("Puppets", first + 1)
    let scale = levelScale(guest) * unit
    let grip = gesture.flatMap { pose -> Point? in
      guard pose.receive > 0 else { return nil }
      let reach = guest == .duck ? Point(x: -70, y: -97) : Point(x: -91, y: -131)
      let chest = Point(x: guest == .raccoon ? -54 : -66, y: -65)
      let place = reach.toward(chest, fraction: pose.hold)
      return center.offset(place.x * scale, place.y * scale)
    }
    // As a paw folds around the bag, project only the length of that sleeve.
    // The torso, head and planted feet keep the customer's perspective.
    func drawArm(near: Bool, turn: Double) -> Point? {
      let pivot = socket(near ? shoulder.x : -shoulder.x * 1.14)
      let width = arm * unit * (near ? 1.0 : 0.93)
      var length = width
      var angle = turn + step.lean
      if let grip, let gesture, let paw = sleeve.tip, paw.y > 0 {
        let dx = grip.x + (near ? 44 : -46) * scale - pivot.x
        let dy = grip.y - pivot.y
        let cross = paw.x * width
        let along = sqrt(max(0, dx * dx + dy * dy - cross * cross))
        let target = atan2(-dx, dy) + atan2(cross, along)
        angle += (target - angle) * gesture.receive
        length += (along / paw.y - width) * gesture.receive
      }
      return stamp(
        sleeve, pivot, width: sleeve.size.width * width, height: sleeve.size.height * length,
        angle: angle, warm: true)
    }
    let farHand = drawArm(near: false, turn: gesture?.far ?? (0.15 - swing))
    // A blink only covers the eye. Use the same upward look from the instant
    // both feet stop until the shopper takes the bag and looks ahead.
    let torso = art.get(gaze == .path ? "StreetGaze" : "Glance", first + (gesture == nil ? 0 : 1))
    let eye = stamp(torso, center, scale: scale, angle: step.lean, warm: true)
    let phase = (time + Double(guest.rawValue) * 1.3).truncatingRemainder(dividingBy: 4.89)
    if !reducedMotion, phase < 0.17, gesture?.bag == nil, let eye, let lid = art.closedEye(guest) {
      stamp(lid, eye, scale: scale, angle: step.lean, warm: true)
    }
    if let gesture {
      if let f = gesture.coin, let hand = farHand {
        let start = hand.offset(-16 * unit, -16 * unit)
        let end =
          playback == .normal
          ? layout.coinSpot : bunnyBase.offset(138 * bunnyScale, -225 * bunnyScale)
        let coin = start.toward(end, fraction: f).offset(0, -sin(.pi * f) * 13)
        stamp(art.get("Goods", 6), coin, width: 34, angle: f * 0.21, warm: true)
      }
      if let f = gesture.bag, let grip {
        // Pass behind the near paw. Match the folded bag on the departing pose.
        let from = layout.offerSpot
        let clearance = max(0, 71 * unit - 0.58 * (grip.x - from.x))
        let bag = from.toward(grip, fraction: f).offset(-clearance * sin(.pi * f), 0)
        stamp(
          art.get("Goods", 5), bag,
          width: 84 + (108 * scale - 84) * f, angle: 0.09 * f, warm: true)
      }
    }
    _ = drawArm(near: true, turn: gesture?.near ?? (-0.07 + swing))
  }
}
