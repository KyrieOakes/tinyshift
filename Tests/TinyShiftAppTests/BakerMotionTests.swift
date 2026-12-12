import TinyShiftCore
import XCTest

@testable import BakeryScene

final class BakerMotionTests: XCTestCase {
  private func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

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
          from: order.start - 1, through: order.delivery + 2.3, by: PlaybackRate.normal.interval)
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
