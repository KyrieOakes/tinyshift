import SpriteKit
import TinyShiftCore
import XCTest

@testable import BakeryScene

final class BakerMotionTests: XCTestCase {
  private func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

  @MainActor func testRabbitWavesWithOneConnectedSleeveInFrontOfEar() async throws {
    for market in Market.allCases {
      let plan = MarketPlan(minutes: 1, seed: 71)
      let scene = MarketScene(market: market, plan: plan)
      let order = plan.orders[0]
      let sleeve = scene.art.get("Aprons", 4)
      let tip = try XCTUnwrap(sleeve.tip)
      let paw = scene.art.get("Aprons", 7)
      let foxPaw = scene.art.get("Aprons", 6)
      let heads = scene.art.bakers.rabbit
      var windows = [order.start - 0.48, order.delivery]
      if market == .spring {
        let street = try XCTUnwrap(scene.neighbors)
        let reply = stride(from: 0.0, to: 45, by: 0.25).lazy
          .flatMap { street.active(at: $0) }.first { $0.waves && !$0.rightward }
        windows.append(try XCTUnwrap(reply).waveStart + 0.12)
      }
      for start in windows {
        var lifted = 0
        for frame in 0...86 {
          let t = start + Double(frame) * PlaybackRate.normal.interval
          scene.present(elapsed: t)
          let pose = scene.layout.rabbit(
            at: t, order: t < order.delivery ? order : nil,
            after: t >= order.delivery ? t - order.delivery : nil,
            reply: scene.answering, calm: false)
          guard pose.wave > 0 else { continue }
          let sprites = scene.children.compactMap { $0 as? SKSpriteNode }.filter { !$0.isHidden }
          let head = try XCTUnwrap(
            sprites.first { $0.texture === heads[pose.body.expression].texture })
          let sleeves = sprites.filter { $0.texture === sleeve.texture }
          let paws = sprites.filter { $0.texture === paw.texture }
          XCTAssertEqual(sleeves.count, 2)
          XCTAssertEqual(paws.count, 2)
          let arm = try XCTUnwrap(sleeves.max { $0.position.x < $1.position.x })
          let hand = try XCTUnwrap(paws.max { $0.position.x < $1.position.x })
          XCTAssertGreaterThan(arm.zPosition, head.zPosition)
          XCTAssertGreaterThan(hand.zPosition, arm.zPosition)
          if market == .evening && t >= order.delivery {
            // At dusk their waving paws share the space between the two bakers.
            let fox = try XCTUnwrap(
              sprites.filter { $0.texture === foxPaw.texture }.min { $0.position.x < $1.position.x }
            )
            let clearance = (fox.size.width + hand.size.width) / 2
            XCTAssertGreaterThan(
              distance(fox.position, hand.position), clearance, "Paws met at \(t)")
          }
          let cuff = arm.convert(CGPoint(x: tip.x, y: -tip.y), to: scene)
          let reach = distance(cuff, hand.position) / pose.body.unit
          XCTAssertEqual(reach, 12 + 12 * pose.wave, accuracy: 0.1, "Cuff to palm at \(t)")
          if pose.wave > 0.8 {
            lifted += 1
            // The outer edge of the ear is 135 px right of the neck in Bunny.png.
            let palm = head.convert(hand.position, from: scene)
            XCTAssertGreaterThan(palm.x, 159, "Hand crossed ear at \(t)")
          }
        }
        XCTAssertGreaterThan(lifted, 10)
      }
    }
  }

  func testJointsMeetTheActualLoavesInEitherShop() throws {
    let plan = MarketPlan(minutes: 40, seed: 0)
    for scene in [CounterLayout(dusk: false), CounterLayout(dusk: true)] {
      for order in plan.orders {
        for (i, kind) in order.items.enumerated() {
          let grip = scene.fox(at: order.grip(i), order: order, after: nil, reply: nil, calm: false)
          let tray = scene.fox(
            at: order.place(i), order: order, after: nil, reply: nil, calm: false)
          XCTAssertEqual(grip.pinch, 1, accuracy: 1e-6)
          XCTAssertEqual(grip.fore, 1, accuracy: 1e-6)
          XCTAssertEqual(
            distance(grip.tip, scene.bin(kind.rawValue).offset(0, -21)), 0, accuracy: 1e-6)
          XCTAssertEqual(
            distance(tray.tip, scene.trayBase.offset(-39 * scene.sign, -25)), 0, accuracy: 1e-6)
          XCTAssertEqual(
            distance(grip.tip, grip.paw), FoxAction.length * scene.foxScale, accuracy: 1e-6)
        }
        func rabbit(at t: Double) -> RabbitAction {
          scene.rabbit(at: t, order: order, after: nil, reply: nil, calm: false)
        }
        let start = try XCTUnwrap(rabbit(at: order.pack - 0.79999).loaf)
        XCTAssertEqual(distance(start, scene.trayBase.offset(0, -15)), 0, accuracy: 0.0001)
        XCTAssertNil(rabbit(at: order.pack).loaf)
        XCTAssertEqual(
          try distance(XCTUnwrap(rabbit(at: order.paid).coin), scene.coinSpot), 0, accuracy: 1e-6)
        let handoff = rabbit(at: order.delivery - 0.33001)
        XCTAssertTrue(handoff.closed)
        XCTAssertEqual(try distance(XCTUnwrap(handoff.bag), scene.offerSpot), 0, accuracy: 0.0001)
        XCTAssertNil(rabbit(at: order.delivery - 0.29).bag)
      }
    }
  }

  func testBothBakersMoveOnIntermediateFramesAndReplayExactly() {
    let dt = PlaybackRate.normal.interval
    let scene = CounterLayout(dusk: false)
    func at(_ t: Double, calm: Bool = false) -> [Double] {
      let f = scene.fox(at: t, order: nil, after: nil, reply: nil, calm: calm)
      let b = scene.rabbit(at: t, order: nil, after: nil, reply: nil, calm: calm)
      return [f.tail, f.body.head, f.paw.x, b.body.head, b.body.base.y, b.near.y]
    }
    let first = at(0)
    let between = at(dt)
    let last = at(2 * dt)
    XCTAssertTrue(zip(first, between).allSatisfy { $0 != $1 })
    XCTAssertTrue(zip(between, last).allSatisfy { $0 != $1 })
    XCTAssertEqual(at(dt), between)
    XCTAssertEqual(at(0, calm: true), at(dt, calm: true))
  }

  func testNoJointJumpsWhenPickingTwiceOrChangingOrders() {
    let plan = MarketPlan(minutes: 40, seed: 0)
    for scene in [CounterLayout(dusk: false), CounterLayout(dusk: true)] {
      for (index, order) in plan.orders.enumerated() {
        func joints(_ time: Double) -> [CGPoint] {
          let served = time >= order.delivery
          let next = served ? plan.orders.dropFirst(index + 1).first : order
          let after = served ? time - order.delivery : nil
          let f = scene.fox(at: time, order: next, after: after, reply: nil, calm: false)
          let b = scene.rabbit(at: time, order: next, after: after, reply: nil, calm: false)
          return [f.body.base, f.paw, f.farPaw, b.body.base, b.near, b.far]
        }
        let markers =
          [
            order.start, order.start + 1.18, order.delivery - 5.12, order.delivery - 4.76,
            order.pack, order.paid, order.offer, order.delivery,
          ]
          + order.items.indices.flatMap { [order.pickStart($0), order.grip($0), order.place($0)] }
        for t in markers {
          let jump = zip(joints(t - 1e-6), joints(t + 1e-6)).map(distance).max()!
          XCTAssertLessThan(jump, 0.05, "Order \(order.delivery), time \(t)")
        }
        var largest = 0.0
        var previous = joints(order.start - 1)
        for t in stride(
          from: order.start - 1, through: order.delivery + 3.6, by: PlaybackRate.normal.interval)
        {
          let current = joints(t)
          largest = max(largest, zip(previous, current).map(distance).max()!)
          previous = current
        }
        XCTAssertLessThan(largest, 35, "Order \(order.delivery)")
      }
    }
  }
}
