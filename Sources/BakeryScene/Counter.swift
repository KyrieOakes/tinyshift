import Foundation
import TinyShiftCore

extension MarketScene {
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

  func resting() {
    let sip = !reducedMotion && time.truncatingRemainder(dividingBy: 11.5) > 9.65
    let nap = time.truncatingRemainder(dividingBy: 19.7) > 12.7
    let f = art.get("Teatime", sip ? 1 : 0)
    let b = art.get("Teatime", nap ? 3 : 2)
    let drift = reducedMotion ? 0 : sin(time * 1.7)
    shadow(foxBase, 262, 34)
    shadow(bunnyBase, 235, 39)
    stamp(f, foxBase.offset(0, 1.9 * drift), scale: foxScale * 0.62, mirror: dusk, warm: true)
    stamp(b, bunnyBase.offset(0, -1.5 * drift), scale: bunnyScale * 0.64, mirror: !dusk, warm: true)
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

    var meeting: Point?
    if let order, case .picking(let index) = frame.service {
      meeting = pick(order, index, now)
    } else {
      idleFox(frame.service, time: now)
    }
    let bag = rabbit(order, frame, now)
    for bread in Loaf.allCases {
      displayBasket(bread, count: frame.inventory.baskets[bread.rawValue])
    }
    shadow(trayBase.offset(0, 18), 163, 34)
    stamp(art.get("Goods", 4), trayBase, width: 130, height: 50, warm: true)
    if let order {
      let picked = frame.inventory.tray
      for (i, item) in picked.enumerated() {
        let offset = picked.count == 1 ? 0 : Double(i) * 41 - 21
        let start = trayBase.offset(offset, -15)
        let progress = ease((now - order.pack + 0.54) / 0.54)
        let target = bag ?? start
        let pos = start.toward(target, fraction: progress).offset(0, -sin(.pi * progress) * 42)
        bread(item, pos, w: 66 - 20 * progress, tilt: -0.16 + 0.09 * Double(i))
      }
      if now >= order.delivery - 2.05 && now < order.offer {
        let bagSpot = (dusk ? bunnyBase.offset(35, -16) : bunnyBase.offset(33, -21))
        shadow(bagSpot.offset(0, 47), 121, 22)
        stamp(art.get("Goods", 5), bagSpot, width: 83, warm: true)
      }
      if let held = frame.inventory.tongs, let meeting {
        bread(held, meeting.offset(0, 6), w: 75 * counterScale, tilt: -0.12)
      }
    }
    let bell = dusk ? Point(x: 202, y: 662) : Point(x: 770, y: 520)
    shadow(bell.offset(0, 26), 91, 21)
    stamp(art.get("Goods", 8), bell, width: 62, warm: true)
  }

  /// Reserve the most accessible spot near the center of the basket for the last piece.
  private func displayBasket(_ kind: Loaf, count: Int) {
    let p = bin(kind.rawValue)
    let w = 157 * counterScale
    let h = 98 * counterScale
    shadow(p.offset(0, 0.42 * h), w * 1.3, 33, 0.78)
    stamp(art.get("Goods", 3), p, width: w, height: h, warm: true)
    let pile = [
      (0, 0), (-32, -5), (35, -7), (-14, -28), (27, -33),
      (-37, -35), (5, -52), (38, -48), (-22, -54), (24, -56),
    ]
    for i in (0..<min(count, pile.count)).reversed() {
      let (dx, dy) = pile[i]
      let spot = p.offset(Double(dx) * counterScale, Double(dy) * counterScale)
      let size = (kind == .croissant ? 69.0 : 60.0) * counterScale
      let tilt = Double((i * 17) % 5 - 2) * 0.11
      bread(kind, spot, w: size, tilt: tilt)
    }
    // Same pixels as the front of the basket, drawn again above the bread.
    let fraction = 90.0 / 297
    stamp(
      art.get("Goods", 9), p.offset(0, h * (1 - fraction) / 2), width: w, height: h * fraction,
      warm: true)
  }

  private func bread(_ kind: Loaf, _ p: Point, w: Double, tilt: Double) {
    var width = w
    var angle = tilt
    if kind == .baguette {
      angle -= 0.28
      width *= 1.13
    }
    if kind == .pretzel { width *= 0.90 }
    shadow(p.offset(2, w * 0.22), w * 1.20, w * 0.51, 0.49)
    stamp(art.get("Goods", kind.rawValue), p, width: width, angle: angle, warm: true)
  }

  private func idleFox(_ service: Service, time t: Double) {
    let offset = reducedMotion ? 0 : sin(t * 1.82) * 1.8
    let pos = foxBase.offset(0, offset)
    let blink = t.truncatingRemainder(dividingBy: 4.15) > 3.95
    let phase = t.truncatingRemainder(dividingBy: 7.6)
    let cell: Cell
    if service == .closed {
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

  /// Key poses are sampled at a lower cadence than the path. The grip and release
  /// contacts are pinned to the inventory clock, even when a renderer skips a tick.
  private func pick(_ order: Order, _ i: Int, _ now: Double) -> Point? {
    let start = order.pickStart(i)
    let local = now - start
    let step = max(1, poseRate)
    let t = floor(local * step) / step
    let kind = order.items[i]
    let at = bin(kind.rawValue)
    let pose: Cell
    let low = kind == .baguette ? art.get("FoxTail", 7) : art.get("Tomato", 4)
    let reach = art.get("FoxTail", 6)
    let hand = at.offset(kind == .pretzel ? 34 * sign : 0, -20)
    let approach = Point(x: hand.x - sign * (low.tip?.x ?? 0) * foxScale, y: at.y - 2)
    let target = trayBase.offset(
      -sign * 34 - sign * (reach.tip?.x ?? 0) * foxScale, -15 - (reach.tip?.y ?? 0) * foxScale)
    var p = foxBase
    if now < order.grip(i) {
      pose =
        t < 0.22
        ? art.get("Tomato", 2)
        : t < 0.5 ? art.get("FoxTail", 3) : t < 0.79 ? art.get("Tomato", 3) : low
      p = foxBase.toward(approach, fraction: ease(local / 0.90))
    } else if now < order.place(i) {
      let travel = (now - order.grip(i)) / (order.place(i) - order.grip(i))
      pose =
        t < 1.20
        ? low
        : t < 1.42
          ? art.get("Tomato", 3)
          : t < 1.61 ? art.get("Tomato", 5) : t < 1.78 ? art.get("Tomato", 6) : reach
      p = approach.toward(target, fraction: ease(travel))
    } else {
      pose = t < 2.23 ? reach : t < 2.43 ? art.get("Tomato", 6) : art.get("Tomato", 5)
      p = target.toward(foxBase, fraction: ease((local - 2) / 0.49))
    }
    let hit = stamp(pose, p, scale: foxScale, mirror: dusk, warm: true)
    // When the jaws dip into the basket, its front obscures the lowest part.
    if let hit, now >= order.grip(i) && local < 1.29 {
      return Point(x: hit.x, y: min(hit.y, at.y - 22))
    }
    return hit
  }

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
      if until > 3.76 {
        pose = 1
      } else if until > 3.05 {
        pose = 2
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
      if let o = order, let visit = visits.first(where: { $0.index == frame.next }),
        t >= visit.atCounter
      {
        let chat = o.start - t
        pose = blink ? 1 : chat > 6.3 ? 3 : chat > 3 ? 4 : 0
      } else {
        pose = blink ? 1 : t.truncatingRemainder(dividingBy: 10) > 8.3 ? 4 : 0
      }
    }
    return stamp(
      art.get(sheet, pose), bunnyBase.offset(x, y), scale: bunnyScale, warm: true)
  }
}
