import Foundation
import TinyShiftCore

extension MarketScene {
  func animatedCounter(_ plan: MarketPlan, _ frame: ShopFrame) {
    let order = frame.next < plan.orders.count ? plan.orders[frame.next] : nil
    let after = frame.next > 0 ? time - plan.orders[frame.next - 1].delivery : nil
    let fox = layout.fox(
      at: time, order: order, after: after, reply: answering, calm: reducedMotion)
    let bunny = layout.rabbit(
      at: time, order: order, after: after, reply: answering, calm: reducedMotion)
    let f = fox.body
    let b = bunny.body
    stamp(
      art.get("Aprons", 1), f.joint(-58, -35), scale: 0.656 * f.unit, angle: fox.tail * sign,
      mirror: dusk, warm: true)
    arm(f, to: fox.farPaw, fox: true, near: false)
    mitten(f, to: fox.farPaw, fox: true, near: false, wave: fox.wave)
    stamp(
      art.get("Aprons", 0), f.base, scale: 0.55 * f.unit, angle: f.lean * sign, mirror: dusk,
      warm: true)
    let neck = f.joint(0, -161 + f.nod)
    shoulderShade(neck, f.unit)
    arm(f, to: fox.paw, fox: true, near: true)
    stamp(
      art.bakers.fox[f.expression], neck, scale: f.unit, angle: sign * (f.lean + f.head),
      mirror: dusk, warm: true)
    if fox.fore < 1 { foxHand(fox, loaf: nil) }

    stamp(art.get("Aprons", 2), b.base, scale: 0.615 * b.unit, angle: b.lean, warm: true)
    if bunny.wave == 0 { arm(b, to: bunny.far, fox: false, near: false) }
    arm(b, to: bunny.near, fox: false, near: true)
    let base = b.joint(-1, -176 + b.nod)
    shoulderShade(base, b.unit)
    stamp(art.bakers.rabbit[b.expression], base, scale: b.unit, angle: b.lean + b.head, warm: true)
    // Keep the entire greeting in front of the ear, including the cuff.
    // Reaching for the tray and handling a bag keep their usual depth.
    if bunny.wave > 0 { wavingArm(bunny) }
    if bunny.bag == nil {
      mitten(b, to: bunny.far, fox: false, near: false, wave: bunny.wave, swing: bunny.wristSwing)
      mitten(b, to: bunny.near, fox: false, near: true)
    }

    for kind in Loaf.allCases { displayBasket(kind, count: frame.inventory.baskets[kind.rawValue]) }
    shadow(trayBase.offset(0, 18), 163, 34)
    stamp(art.get("Goods", 4), trayBase, width: 130, height: 50, warm: true)
    if fox.fore > 0 {
      // Bring the working sleeve in front of tall loaves at the same elbow and cuff.
      arm(f, to: fox.paw, fox: true, near: true, alpha: fox.fore)
      foxHand(fox, loaf: frame.inventory.tongs, alpha: fox.fore)
    }
    if let order {
      if let bag = bunny.bag {
        let depth = 1 - bunny.bagLift
        shadow(bag.offset(0, 46), 111, 19, 0.39 * bunny.bagLift)
        if bunny.closed {
          stamp(art.get("Goods", 5), bag, width: 84, angle: bunny.bagAngle, warm: true)
        } else {
          stamp(
            art.get("Aprons", 5), bag, scale: 0.254, angle: bunny.bagAngle,
            alpha: 1 - depth, warm: true)
        }
        mitten(b, to: bunny.far, fox: false, near: false, wave: bunny.wave)
        mitten(b, to: bunny.near, fox: false, near: true)
      }
      if let coin = bunny.coin {
        stamp(art.get("Goods", 6), coin, width: 34, angle: 0.21, warm: true)
      }
      for (i, item) in frame.inventory.tray.enumerated() {
        let offset = order.items.count == 1 ? 0.0 : (i == 0 ? sign * 21 : -sign * 21)
        let drop = ease((time - order.place(i)) / 0.29)
        let seat = trayBase.offset(offset, -15)
        let rest = trayBase.offset(-39 * sign, -19).toward(seat, fraction: drop)
        let take = ease((time - order.pack + 0.80) / 0.52)
        let pos = bunny.loaf?.offset(offset * (1 - 0.62 * take), -Double(i) * 11 * take) ?? rest
        bread(
          item, pos, w: 66 + (1 - drop) * (75 * counterScale - 66) - 18 * take,
          tilt: -0.12 - 0.04 * drop + 0.09 * Double(i) * take)
      }
      if let bag = bunny.bag, !bunny.closed, time > order.pack - 0.25 {
        stamp(art.bakers.bagFront, bag, scale: 0.254, angle: bunny.bagAngle, warm: true)
      }
    }
    drawBell()
  }

  private func shoulderShade(_ neck: Point, _ s: Double) {
    shadow(neck.offset(0, 1), s * 170, s * 28, 0.32)
  }

  private func foxHand(_ fox: FoxAction, loaf: Loaf?, alpha: Double = 1) {
    let f = fox.body
    let unit = FoxAction.length / 305 * f.unit
    let angle = fox.gripAngle
    let pinch = 0.038 * fox.pinch
    if fox.tool > 0 {
      stamp(
        art.bakers.upperJaw, fox.paw, scale: unit,
        height: art.bakers.upperJaw.size.height * unit * 0.58, angle: sign * (angle + 0.04 + pinch),
        alpha: fox.tool * alpha, mirror: dusk, warm: true)
      if let loaf {
        bread(
          loaf, fox.tip.offset(0, 6), w: 75 * counterScale,
          tilt: -0.12 + 0.07 * sin(.pi * fox.pinch))
      }
      stamp(
        art.bakers.lowerJaw, fox.paw, scale: unit,
        height: art.bakers.lowerJaw.size.height * unit * 0.58,
        angle: sign * (angle + 0.092 - pinch),
        alpha: fox.tool * alpha, mirror: dusk, warm: true)
    }
    mitten(f, to: fox.paw, fox: true, near: true, alpha: alpha)
  }

  /// Only an extended arm reveals the top of a second sleeve, behind the elbow.
  private func arm(_ body: BakerPose, to end: Point, fox: Bool, near: Bool, alpha: Double = 1) {
    let side = near ? -1.0 : 1.0
    let shoulder = body.joint((fox ? 66 : 71) * side, fox ? -121 : -129)
    let u = body.unit
    let span = hypot(end.x - shoulder.x, end.y - shoulder.y) / u
    let extensionAmount = ease((span - 81) / 70)
    let elbow = shoulder.toward(end, fraction: 0.35 * extensionAmount)
      .offset(side * body.facing * 6 * u * extensionAmount, 7 * u * extensionAmount)
    let cuff = art.get("Aprons", fox ? 3 : 4)
    let scale = u * (fox ? 0.309 : 0.283) * (near ? 1 : 0.93)
    let axis = fox ? 1.692 : 1.626
    if extensionAmount > 0 {
      let top = fox ? art.bakers.foxSleeve : art.bakers.bunnySleeve
      let angle = atan2(elbow.y - shoulder.y, elbow.x - shoulder.x) - axis
      stamp(
        top, shoulder, scale: scale * 0.94, angle: angle, alpha: extensionAmount * alpha, warm: true
      )
    }
    let theta = atan2(end.y - elbow.y, end.x - elbow.x)
    let d = hypot(end.x - elbow.x, end.y - elbow.y)
    let k = min(1.32, max(0.75, (d - 12 * u) / (204 * scale)))
    stamp(
      cuff, elbow, width: cuff.size.width * scale, height: cuff.size.height * scale * k,
      angle: theta - axis, alpha: alpha, warm: true)
  }

  /// One puff sleeve from elbow to wrist. Allow more of the palm to show
  /// when it faces the viewer, without adding a second sleeve as it extends.
  private func wavingArm(_ rabbit: RabbitAction) {
    let elbow = rabbit.waveElbow
    let u = rabbit.body.unit
    let scale = u * 0.283 * 0.93
    let cuff = art.get("Aprons", 4)
    guard let seam = cuff.tip, seam.y > 0 else {
      arm(rabbit.body, to: rabbit.far, fox: false, near: false)
      return
    }
    let theta = atan2(rabbit.far.y - elbow.y, rabbit.far.x - elbow.x)
    let d = hypot(rabbit.far.x - elbow.x, rabbit.far.y - elbow.y)
    let wrist = d - (12 + 12 * rabbit.wave) * u
    // Match the cuff marker in Frames.json after lengthening the sleeve.
    let cross = seam.x * scale
    let along = sqrt(max(0, wrist * wrist - cross * cross))
    stamp(
      cuff, elbow, width: cuff.size.width * scale, height: cuff.size.height * along / seam.y,
      angle: theta - atan2(along, cross), warm: true)
  }

  private func mitten(
    _ body: BakerPose, to end: Point, fox: Bool, near: Bool, wave: Double = 0,
    swing: Double? = nil, alpha: Double = 1
  ) {
    let turn = swing ?? min(1, max(-1, (end.x - body.base.x - body.facing * 153 * body.unit) / 17))
    let angle = (near ? -0.29 : -0.62) + wave * (0.16 + 0.4 * turn)
    let w = (fox ? 62.0 : 61.0) * body.unit
    stamp(
      art.get("Aprons", fox ? 6 : 7), end, width: w, height: w * 0.92, angle: angle, alpha: alpha,
      warm: true)
    if wave > 0.45 {
      let pad = fox ? art.bakers.foxPad : art.bakers.bunnyPad
      stamp(
        pad, end, width: w * (fox ? 0.68 : 0.51), angle: angle + 0.14,
        alpha: ease((wave - 0.45) / 0.55), warm: true)
    }
  }
}
