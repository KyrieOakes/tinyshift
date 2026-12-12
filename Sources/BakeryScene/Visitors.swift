import Foundation
import TinyShiftCore

extension MarketScene {
  /// Paint the person farther up the path first. A customer's presence is entirely
  /// determined by their own route, never by the current transaction state.
  func visitors(_ plan: MarketPlan, _ frame: ShopFrame) {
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
      case .counter:
        if gaze == .greeting {
          walk(guest, visit.approach.sample(visit.approach.duration), gaze: gaze)
        } else {
          checkout(visit, frame)
        }
      case .carrying:
        walk(
          guest, visit.exit.sample(t - visit.depart, calm: reducedMotion), carrying: true,
          gaze: gaze)
      }
    }
    // A small holdout cut from the original plate puts the path behind the fountain and planters.
    if atFlowers && !dusk {
      stamp(art.flowers, Point(x: 1292, y: 695), width: 586, height: 594)
    }
    if !dusk && !reducedMotion { fountain() }
  }

  private func checkout(_ visit: Visit, _ frame: ShopFrame) {
    let t = time
    let order = visit.order
    let guest = order.guest
    let current = visit.approach.to
    let p = current.point
    let size = current.scale
    let since = t - order.start
    let left = order.delivery - t
    let offeringCoin = frame.service == .payment && t < order.paid - 0.32
    let pose: CustomerPose
    if offeringCoin {
      pose = .paying
    } else if frame.service == .offering || (since > 0.55 && since < 1.8)
      || (since > 2.7 && since < 3.4 && guest != .bear)
      || (t > order.paid - 0.32 && t < order.paid + 0.14)
    {
      pose = .receiving
    } else {
      pose = .waiting
    }
    stand(guest, current, pose: pose)
    let pos = bunnyBase
    if t >= order.paid - 0.32 && t < order.paid {
      let num = guest.rawValue * 3 + 1
      let coin = art.get("Shopping", num).tip ?? Point(x: -110, y: -232)
      let from = p.offset(coin.x * size, coin.y * size)
      let to =
        playback == .normal ? layout.coinSpot : pos.offset(138 * bunnyScale, -225 * bunnyScale)
      let f = ease((t - order.paid + 0.32) / 0.32)
      let spot = from.toward(to, fraction: f).offset(0, -sin(.pi * f) * 13)
      stamp(art.get("Goods", 6), spot, width: 34, angle: f * 0.21, warm: true)
    }
    if left < 0.33 || (playback == .normal && left == 0.33) {
      // A closed bag passes through the customer's outstretched paws before
      // meeting the bag in the first carrying pose. No duplicate bag is drawn.
      let start = layout.offerSpot
      let hand = p.offset(-107 * size, -209 * size)
      let chest = p.offset(-90 * size, -128 * size)
      let f = ease((0.33 - left) / 0.33)
      let a = start.toward(hand, fraction: f)
      let b = hand.toward(chest, fraction: f)
      let bag = a.toward(b, fraction: f)
      stamp(art.get("Goods", 5), bag, width: 84 + (91 * size - 84) * f, angle: 0.09 * f, warm: true)
    }
  }

  private enum CustomerPose { case waiting, paying, receiving }

  private func stand(_ guest: Guest, _ mark: Walk.Mark, pose: CustomerPose) {
    let first = 3 * guest.rawValue
    let cycle = (time + Double(first) * 1.75).truncatingRemainder(dividingBy: 5.15)
    let sniff = pose == .waiting && !reducedMotion && cycle < 0.39
    if sniff || pose == .receiving {
      let sway = reducedMotion ? 0 : sin(time * 2.3 + Double(first))
      let left = Walk.Foot(ground: mark.point.offset(-29 * mark.scale, -6 * mark.scale))
      let right = Walk.Foot(ground: mark.point.offset(29 * mark.scale, 0))
      let still = Walk.Sample(
        mark: mark, feet: [left, right], rise: 1.6 * sway, lean: 0.012 * sway, swing: 0)
      walk(guest, still, gesture: sniff ? 1 : 2)
      return
    }
    let body: Cell
    let factor = mark.scale
    let p = mark.point
    let lean: Double
    switch pose {
    case .waiting, .receiving:
      body = art.get("Shopping", first)
      lean = reducedMotion ? 0 : sin(time * 1.35 + Double(first)) * 0.012
    case .paying:
      body = art.get("Shopping", first + 1)
      lean = 0
    }
    shadow(p.offset(0, -1), 250 * factor, 46 * factor, 0.73)
    shadow(p.offset(10 * factor, -3), 175 * factor, 28 * factor, 0.58)
    stamp(body, p, scale: factor, angle: lean, warm: true)
  }

  private func walk(
    _ guest: Guest, _ step: Walk.Sample, carrying: Bool = false, gaze: Visit.Gaze = .forward,
    gesture: Int? = nil
  ) {
    let first = guest.rawValue * 3
    let base = step.mark
    let size = base.scale
    let hem: Double
    let bodyScale: Double
    let footScale: Double
    switch guest {
    case .bear: (hem, bodyScale, footScale) = (48, 0.97, 0.37)
    case .duck: (hem, bodyScale, footScale) = (39, 0.93, 0.345)
    case .raccoon: (hem, bodyScale, footScale) = (55, 0.95, 0.395)
    case .hedgehog: (hem, bodyScale, footScale) = (58, 0.945, 0.383)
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
    if let gesture {
      stamp(
        art.get("Greetings", first + gesture), center, scale: size * bodyScale,
        angle: step.lean, warm: true)
    } else if carrying {
      let sheet = gaze == .seller ? "WalkTops" : gaze == .path ? "StreetGaze" : "Glance"
      stamp(
        art.get(sheet, first + 2), center,
        scale: size * (gaze == .seller ? bodyScale : self.levelScale(guest)),
        angle: step.lean, warm: true)
    } else {
      stride(guest, step, center, gaze: gaze)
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
  private func stride(_ guest: Guest, _ step: Walk.Sample, _ center: Point, gaze: Visit.Gaze) {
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
    stamp(
      art.get("Puppets", first + 1), socket(-shoulder.x * 1.14),
      scale: arm * unit * 0.93, angle: 0.15 - swing + step.lean, warm: true)
    let blink =
      gaze != .greeting && (time + Double(first) * 0.83).truncatingRemainder(dividingBy: 4.5) < 0.18
    let sheet = blink || gaze == .path ? "StreetGaze" : "Glance"
    stamp(
      art.get(sheet, first + (blink || gaze == .greeting ? 1 : 0)), center,
      scale: levelScale(guest) * unit, angle: step.lean, warm: true)
    stamp(
      art.get("Puppets", first + 1), socket(shoulder.x), scale: arm * unit,
      angle: -0.07 + swing + step.lean, warm: true)
  }
}
