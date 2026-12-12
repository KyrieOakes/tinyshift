import Foundation
import TinyShiftCore

extension MarketScene {
  private func counter(_ guest: Guest) -> Point {
    let x = dusk ? 533.0 : 919.0
    let y = dusk ? 1044.0 : 773.0
    switch guest {
    case .bear: return Point(x: x, y: y)
    case .raccoon: return Point(x: x - 12, y: y - 5)
    case .duck: return Point(x: x - 29, y: y - 34)
    case .hedgehog: return Point(x: x - 13, y: y - 12)
    }
  }

  private func guestScale(_ who: Guest) -> Double {
    let regular: Double
    switch who {
    case .bear: regular = 0.96
    case .duck: regular = 0.76
    case .raccoon: regular = 0.84
    case .hedgehog: regular = 0.88
    }
    return regular * (dusk ? 1.36 : 1)
  }

  func visitors(_ plan: MarketPlan, _ frame: ShopFrame) {
    let t = frame.time
    let orders = plan.orders
    let next = frame.next
    let previous = next > 0 ? orders[next - 1] : nil
    let since = t - (previous?.delivery ?? 0)
    // A pedestrian farther down the lane is independent of the transaction queue.
    if !reducedMotion && frame.service == .idle && since > 8 {
      let walk = (since - 8).truncatingRemainder(dividingBy: 33)
      if walk < 14 {
        let d = walk / 14
        let guest = Guest.allCases[(Int(t / 33) + 2) % Guest.allCases.count]
        let p =
          dusk
          ? Point(x: 1470 - d * 560, y: 679 + d * 82)
          : Point(x: 1134 - d * 300, y: 449 + d * 65)
        show(
          guest, at: p, state: .walking, scale: 0.26 + d * 0.17,
          alpha: min(ease(d * 6), ease((1 - d) * 6)))
      }
    }
    if let previous, since < 4.4 {
      let base = counter(previous.guest)
      let d = reducedMotion ? 0 : ease((since - 0.4) / 4)
      let p = base.offset(d * 410, 432 * d)
      show(
        previous.guest, at: p, state: .leaving, scale: 1 + 0.18 * d,
        alpha: reducedMotion && since > 2 ? 0 : 1, flip: since > 0.65)
    }
    guard next < orders.count else { return }
    let order = orders[next]
    let until = order.start - t
    // Browsing and deciding take a variable amount of time. Early visitors
    // can be on screen together before the next purchase is actually made.
    let lead = min(56, max(6, (order.start - (previous?.delivery ?? 0)) * 0.7))
    let appear = next == 0 ? -5.0 : max((previous?.delivery ?? 0) + 0.6, order.start - lead)
    if t >= appear {
      let d = reducedMotion ? 1 : ease((t - appear) / min(5.0, max(1.8, lead - 0.5)))
      let start = dusk ? Point(x: 1050, y: 824) : Point(x: 1182, y: 564)
      let p = start.toward(counter(order.guest), fraction: d)
      let state: CustomerPose
      if d < 0.99 {
        state = .walking
      } else if frame.service == .payment && t < order.paid {
        state = .paying
      } else if frame.service == .offering || (frame.service == .hello && t - order.start > 0.55) {
        state = .receiving
      } else {
        state = .waiting
      }
      show(
        order.guest, at: p, state: state, scale: 0.42 + 0.58 * d,
        alpha: reducedMotion ? 1 : ease((t - appear) * 1.4))
      let untilDelivery = order.delivery - t
      if untilDelivery < 0.50 {
        // For these poses the bag leaves the seller's baked-in image, moves
        // between two calibrated hand positions, then becomes part of the buyer.
        let hand = bunnyBase.offset(12 + 151 * bunnyScale, 6 - 155 * bunnyScale)
        let reach = p.offset(-113 * guestScale(order.guest), -247 * guestScale(order.guest))
        let u = ease((0.50 - untilDelivery) / 0.47)
        let bag = hand.toward(reach, fraction: u)
        stamp(art.get("Goods", 5), bag, width: 82 + 9 * u, angle: -0.06 + u * 0.12, warm: true)
      }
    }
    guard t >= appear, until < 27 else { return }
    let count = min(2, orders.count - next - 1)
    for i in 0..<count {
      let guest = orders[next + 1 + i].guest
      let base =
        dusk ? Point(x: 828 + 193 * i, y: 1022 - 56 * i) : Point(x: 705 - 179 * i, y: 890 + 84 * i)
      let enter = next == 0 ? 1 : ease((t - max(appear, order.start - 27) - Double(i)) / 3.6)
      let leave = ease((t - order.delivery + 2.4 - Double(i) * 0.18) / 2.2)
      let amount = min(enter, 1 - leave)
      guard amount > 0.001 else { continue }
      let p =
        reducedMotion ? base : base.offset((1 - amount) * (dusk ? 185 : -108), (1 - amount) * 242)
      show(
        guest, at: p, state: amount < 0.99 ? .walking : .waiting,
        scale: (dusk ? 0.68 : 0.85) - 0.055 * Double(i), alpha: amount, flip: !dusk)
    }
  }

  private enum CustomerPose { case walking, waiting, paying, receiving, leaving }

  private func show(
    _ guest: Guest, at p: Point, state: CustomerPose, scale: Double,
    alpha: Double = 1, flip: Bool = false
  ) {
    let first = 3 * guest.rawValue
    let factor = scale * guestScale(guest)
    let step = time * 3.25
    let body: Cell
    var lift = 0.0
    var lean = 0.0
    switch state {
    case .walking:
      body = art.get("Visitors", first + Int(step * 2) % 2)
      lift = abs(sin(step * .pi)) * 5.2
      lean = sin(step * 2 * .pi) * 0.018
    case .waiting:
      body = art.get("Shopping", first)
      if !reducedMotion { lean = sin(time * 1.35 + Double(first)) * 0.013 }
    case .receiving:
      body = art.get("Visitors", first + 2)
    case .paying:
      body = art.get("Shopping", first + 1)
    case .leaving:
      body = art.get("Shopping", first + 2)
      if !reducedMotion {
        lift = abs(sin(step * .pi)) * 5.6
        lean = sin(step * .pi) * 0.026
      }
    }
    shadow(p.offset(0, -1), 250 * factor, 46 * factor, 0.73 * alpha)
    shadow(p.offset(13 * factor, -3), 176 * factor, 28 * factor, 0.6 * alpha)
    stamp(
      body, p.offset(0, -lift * factor), scale: factor, angle: lean, alpha: alpha, mirror: flip,
      warm: true)
  }
}
