import Foundation
import TinyShiftCore

extension MarketScene {
  var layout: CounterLayout { CounterLayout(dusk: dusk) }
  var foxBase: Point { layout.foxBase }
  var bunnyBase: Point { layout.bunnyBase }
  var foxScale: Double { layout.foxScale }
  var bunnyScale: Double { layout.bunnyScale }
  var counterScale: Double { layout.counterScale }
  var trayBase: Point { layout.trayBase }
  var sign: Double { layout.sign }
  func bin(_ index: Int) -> Point { layout.bin(index) }

  func resting() {
    let sip = !reducedMotion && time.truncatingRemainder(dividingBy: 11.5) > 9.65
    let nap = time.truncatingRemainder(dividingBy: 19.7) > 12.7
    let f = art.get("Teatime", sip ? 1 : 0)
    let b = art.get("Teatime", nap ? 3 : 2)
    let drift = reducedMotion ? 0 : sin(time * 1.7)
    let full = playback == .normal && !reducedMotion
    let foxSway = full ? 0.016 * sin(time * 1.13) : 0
    let rabbitSway = full ? 0.019 * sin(time * 0.93 + 1.1) : 0
    shadow(foxBase, 262, 34)
    shadow(bunnyBase, 235, 39)
    stamp(
      f, foxBase.offset(0, 1.9 * drift), scale: foxScale * 0.62, angle: foxSway, mirror: dusk,
      warm: true)
    stamp(
      b, bunnyBase.offset(0, -1.5 * drift), scale: bunnyScale * 0.64, angle: rabbitSway,
      mirror: !dusk, warm: true)
    let table = dusk ? Point(x: 478, y: 671) : Point(x: 498, y: 565)
    shadow(table.offset(0, 23), 252, 44)
    stamp(art.get("Goods", 4), table, width: 210, height: 74, warm: true)
    bread(.croissant, table.offset(-25, -10), w: 91, tilt: 0.09)
    bread(.pretzel, table.offset(44, -18), w: 62, tilt: -0.12)
    stamp(art.get("Goods", 8), table.offset(210, -6), width: 77, warm: true)
  }

  func serving(_ plan: MarketPlan, _ frame: ShopFrame) {
    let order = frame.next < plan.orders.count ? plan.orders[frame.next] : nil
    let now = frame.time
    shadow(foxBase, 253, 46, 0.50)
    shadow(bunnyBase, 225, 44, 0.55)

    if playback == .normal {
      animatedCounter(plan, frame)
      return
    }
    var grip: Grip?
    if let order, case .picking(let index) = frame.service {
      grip = pick(order, index, now)
    } else {
      idleFox(frame.service, time: now)
    }
    let paw = rabbit(order, frame, now)
    for bread in Loaf.allCases {
      displayBasket(bread, count: frame.inventory.baskets[bread.rawValue])
    }
    shadow(trayBase.offset(0, 18), 163, 34)
    stamp(art.get("Goods", 4), trayBase, width: 130, height: 50, warm: true)
    if let order {
      let picked = frame.inventory.tray
      for (i, item) in picked.enumerated() {
        // Keep the first loaf's place when a second one arrives. Ease off
        // the last measured tong contact instead of jumping to the tray centre.
        let offset = order.items.count == 1 ? 0.0 : (i == 0 ? sign * 21 : -sign * 21)
        let drop = ease((now - order.place(i)) / 0.29)
        let contact = trayBase.offset(-39 * sign, -19)
        let start = contact.toward(trayBase.offset(offset, -15), fraction: drop)
        let left = order.pack - now
        let progress = ease((0.8 - left) / 0.67)
        let take = ease((0.8 - left) / 0.16)
        // The paw, not an independent parabola, takes the bread off the tray.
        // When two are sold together they nest in a small stack in the same paw.
        let hand = paw?.offset(offset * 0.44, -Double(i) * 12) ?? start
        let pos = start.toward(hand, fraction: take)
        bread(
          item, pos, w: 66 + (1 - drop) * (75 * counterScale - 66) - 18 * progress,
          tilt: -0.16 + 0.09 * Double(i))
      }
      if let paw, !picked.isEmpty, order.pack - now < 0.14 {
        // Repeat just the bag's foreground over the loaf as it disappears inside.
        let scale = bunnyScale * liftScale
        stamp(art.get("BunnyLift", 6), paw.offset(6 * scale, 64 * scale), scale: scale, warm: true)
      }
      if now >= order.delivery - 2.05 && now < order.offer {
        let bagSpot = (dusk ? bunnyBase.offset(35, -16) : bunnyBase.offset(33, -21))
        shadow(bagSpot.offset(0, 47), 121, 22)
        stamp(art.get("Goods", 5), bagSpot, width: 83, warm: true)
      }
      // Only the nearer sleeve and tool come over the rim. The baker's
      // apron and far paw remain behind the bread and never cover the basket.
      if let grip {
        if let arm = grip.foreground {
          stamp(arm, grip.origin, scale: grip.scale, mirror: dusk, warm: true)
        }
        if let held = frame.inventory.tongs {
          bread(held, grip.tip.offset(0, 6), w: 75 * counterScale, tilt: -0.12)
        }
      }
    }
    drawBell()
  }

  func drawBell() {
    let bell = dusk ? Point(x: 202, y: 662) : Point(x: 770, y: 520)
    shadow(bell.offset(0, 26), 91, 21)
    stamp(art.get("Goods", 8), bell, width: 62, warm: true)
  }

  /// Reserve the most accessible spot near the center of the basket for the last piece.
  func displayBasket(_ kind: Loaf, count: Int) {
    let p = bin(kind.rawValue)
    let w = 157 * counterScale
    let h = 98 * counterScale
    shadow(p.offset(0, 0.42 * h), w * 1.3, 33, 0.78)
    stamp(art.get("Goods", 3), p, width: w, height: h, warm: true)
    let pile = [
      (0, 0), (-32, -5), (35, -7), (-14, -28), (27, -33),
      (-37, -35), (5, -52), (38, -48), (-22, -54), (24, -56),
    ]
    // Fresh loaves settle into the baskets in order, once the previous guest has left.
    let start = plan?.batchStart ?? 0
    let refill = start + MarketPlan.farewell + Double(kind.rawValue) * 0.18
    let appear = start > 0 && !reducedMotion ? ease((time - refill) / 0.48) : 1
    let lift = -14 * (1 - appear)
    for i in (0..<min(count, pile.count)).reversed() {
      if playback == .normal, i == 0 {
        // The front loaf is already between the tips when grip transfers ownership.
        bread(kind, p.offset(0, -15 + lift), w: 75 * counterScale, tilt: -0.12, alpha: appear)
        continue
      }
      let (dx, dy) = pile[i]
      let spot = p.offset(Double(dx) * counterScale, Double(dy) * counterScale)
      let size = (kind == .croissant ? 69.0 : 60.0) * counterScale
      let tilt = Double((i * 17) % 5 - 2) * 0.11
      bread(kind, spot.offset(0, lift), w: size, tilt: tilt, alpha: appear)
    }
    // Same pixels as the front of the basket, drawn again above the bread.
    let fraction = 90.0 / 297
    stamp(
      art.get("Goods", 9), p.offset(0, h * (1 - fraction) / 2), width: w, height: h * fraction,
      warm: true)
  }

  func bread(_ kind: Loaf, _ p: Point, w: Double, tilt: Double, alpha: Double = 1) {
    var width = w
    var angle = tilt
    if kind == .baguette {
      angle -= 0.28
      width *= 1.13
    }
    if kind == .pretzel { width *= 0.90 }
    shadow(p.offset(2, w * 0.22), w * 1.20, w * 0.51, 0.49 * alpha)
    stamp(art.get("Goods", kind.rawValue), p, width: width, angle: angle, alpha: alpha, warm: true)
  }

  private func idleFox(_ service: Service, time t: Double) {
    let offset = reducedMotion ? 0 : sin(t * 1.82) * 1.8
    let pos = foxBase.offset(0, offset)
    let blink = t.truncatingRemainder(dividingBy: 4.15) > 3.95
    let phase = t.truncatingRemainder(dividingBy: 7.6)
    let cell: Cell
    if service == .closed || (service == .idle && replying && dusk) {
      cell = art.get("Tomato", 8)
    } else if blink || service == .payment {
      cell = art.get("Tomato", 1)
    } else if service == .hello {
      cell = art.get("Tomato", 2)
    } else if service == .ready {
      cell = art.get("Tomato", 5)
    } else if service == .idle && !reducedMotion && phase < 3.3 {
      let tail = [1, 0, 0, 0, 1, 2, 2, 1, 0, 0, 1]
      cell = art.get("FoxTail", tail[min(tail.count - 1, Int(phase / 0.3))])
    } else {
      cell = art.get("Tomato", 0)
    }
    stamp(cell, pos, scale: foxScale, mirror: dusk, warm: true)
  }

  private struct Grip {
    let foreground: Cell?
    let origin: Point
    let scale: Double
    let tip: Point
  }

  /// The near paw keeps the same pair of tongs from the basket to the tray.
  /// Anchors on the apron hem and the jaws are measured separately on each drawing.
  private func pick(_ order: Order, _ i: Int, _ now: Double) -> Grip? {
    let local = now - order.pickStart(i)
    let t = floor(local * Double(playback.rawValue)) * playback.interval
    let kind = order.items[i]
    let at = bin(kind.rawValue)
    let low = kind == .baguette ? art.get("FoxCarry", 5) : art.get("Tomato", 4)
    let carryScale = foxScale * 0.808
    let lowScale = kind == .baguette ? carryScale : foxScale
    let hand = at.offset(kind == .pretzel ? 28 * sign : 0, -20)
    let approach = Point(x: hand.x - sign * (low.tip?.x ?? 0) * lowScale, y: at.y - 4)
    let reach = art.get("FoxCarry", 4)
    let tray = trayBase.offset(-sign * 39, -25)
    let target = tray.offset(
      -sign * (reach.tip?.x ?? 0) * carryScale, -(reach.tip?.y ?? 0) * carryScale)
    let pose: Cell
    let p: Point
    var scale = carryScale
    var layer: Int?
    if now < order.grip(i) {
      if t < 0.79 {
        scale = foxScale
        pose =
          t < 0.22 ? art.get("Tomato", 2) : t < 0.5 ? art.get("FoxTail", 3) : art.get("Tomato", 3)
      } else {
        scale = lowScale
        pose = low
      }
      p = foxBase.toward(approach, fraction: ease(local / 0.90))
    } else if now < order.place(i) {
      let travel = (now - order.grip(i)) / (order.place(i) - order.grip(i))
      if t < 1.07 {
        pose = low
        scale = lowScale
      } else {
        let frame =
          t < 1.23 ? (kind == .baguette ? 5 : 0) : t < 1.39 ? 1 : t < 1.57 ? 2 : t < 1.79 ? 3 : 4
        pose = art.get("FoxCarry", frame)
        layer = frame
      }
      p = approach.toward(target, fraction: ease(travel)).offset(0, -9 * sin(.pi * travel))
    } else {
      let frame = t < 2.17 ? 4 : (t < 2.33 ? 3 : t < 2.43 ? 2 : 1)
      pose = art.get("FoxCarry", frame)
      layer = frame
      p = target.toward(foxBase, fraction: ease((local - 2) / 0.49))
    }
    guard var hit = stamp(pose, p, scale: scale, mirror: dusk, warm: true) else { return nil }
    if now >= order.grip(i) && local < 1.29 {
      hit.y = min(hit.y, at.y - 22)
    }
    return Grip(foreground: layer.flatMap { art.arms[$0] }, origin: p, scale: scale, tip: hit)

  }

  private var liftScale: Double { 0.805 }
  private func rabbit(_ order: Order?, _ frame: ShopFrame, _ t: Double) -> Point? {
    let since = t - (order?.start ?? 0)
    let until = (order?.delivery ?? 0) - t
    let blink = t.truncatingRemainder(dividingBy: 5.83) > 5.63
    var x = 0.0
    var y = reducedMotion ? 0 : 1.5 * cos(t * 1.6)
    var sheet = "Bunny"
    var pose = 0
    switch frame.service {
    case .hello:
      pose = since < 1.15 ? 2 : 3
    case .picking:
      // Xiao Bai leans towards the buyer as Tomato crosses to the tray.
      // Ease back before opening the bag. This keeps both faces unobscured.
      if let order {
        let part = (t - order.pickStart(0)).truncatingRemainder(dividingBy: 2.5)
        let room = ease((part - 0.68) / 0.96) * ease((2.64 - part) / 0.63)
        x += sign * (dusk ? 42 : 68) * room
        y -= 4 * room
      }
      let talk = [3, 3, 4, 3, 0, 4, 4, 3, 3, 4, 1, 4, 0, 4]
      pose = talk[Int(since * 3.1) % talk.count]
    case .ready:
      pose = until > 4.53 ? 4 : 5
      if until < 4.23 {
        sheet = "BunnyService"
        pose = 0
      }
    case .bagging:
      sheet = "BunnyService"
      if until > 3.85 {
        pose = 1
      } else if until > 2.85 {
        // Critical entry into the bag follows the same timestamp as the cover layer.
        let left = (order?.pack ?? t) - t
        let frame =
          left > 0.66
          ? 0 : left > 0.52 ? 1 : left > 0.39 ? 2 : left > 0.26 ? 3 : left >= 0.14 ? 4 : 5
        return stamp(
          art.get("BunnyLift", frame), bunnyBase, scale: bunnyScale * liftScale, warm: true)
      } else if until > 2.70 {
        pose = 3
      } else if until > 2.42 {
        pose = 4
      } else {
        pose = 5
      }
      y += 3 * sin(until * 4)
    case .payment:
      if let paid = order?.paid, t < paid {
        sheet = "BunnyService"
        pose = 6
        x = 8 * ease((2.05 - until) / 0.48)
        y += 5 * ease((2.05 - until) / 0.48)
      } else {
        pose = until > 1.1 ? 8 : 5
      }
    case .offering:
      sheet = "BunnyService"
      x = 18 * ease((0.95 - until) / 0.6)
      y += 10 * ease((0.95 - until) / 0.6)
      if until > 0.7 {
        pose = 7
      } else if until > 0.33 {
        pose = 8
      } else {
        sheet = "Bunny"
        pose = 5
      }
    case .closed:
      pose = 2
    case .idle:
      if let visit = visits.first(where: { $0.index == frame.next }), t >= visit.stepUp {
        // Catch the customer's eye on the final approach, then greet them.
        pose = t < visit.atCounter ? 4 : 3
      } else if replying && !dusk {
        pose = 2
      } else {
        pose = blink ? 1 : t.truncatingRemainder(dividingBy: 10) > 8.3 ? 4 : 0
      }
    }
    return stamp(
      art.get(sheet, pose), bunnyBase.offset(x, y), scale: bunnyScale, warm: true)
  }
}
