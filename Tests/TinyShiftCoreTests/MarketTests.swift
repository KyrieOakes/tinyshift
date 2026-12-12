import XCTest

@testable import TinyShiftCore

final class MarketTests: XCTestCase {
  func testOvertimeRefillsAreBoundedAndEachFullMinuteSellsExactlyOne() throws {
    for length in [1, 4, 40, 120] {
      for seed in 0..<24 {
        let initial = MarketPlan(minutes: length, seed: UInt64(seed))
        let original = try JSONEncoder().encode(initial)
        let restored = try JSONDecoder().decode(MarketPlan.self, from: original)
        XCTAssertEqual(initial.batch(at: initial.refillAt - 0.01), initial)
        for extra in [0, 1, 3, 5, 6, 7, 59, 121, 1440, 10_000] {
          let time = initial.duration + Double(extra * 60)
          let batch = initial.batch(at: time)
          XCTAssertEqual(batch.cumulativeSales(at: time), length + extra)
          XCTAssertEqual(batch.cumulativeSales(at: time - 0.01), length + extra - 1)
          let next = restored.batch(at: time + 8)
          XCTAssertEqual(next, initial.batch(at: time + 8))
          XCTAssertEqual(next.cumulativeSales(at: time + 8), length + extra)
          XCTAssertEqual(next.orders.count, 6)
          XCTAssertTrue(next.orders.allSatisfy { $0.items.count == 1 })
          XCTAssertEqual(next.snapshot(at: time + 8).inventory.total, 6)
          XCTAssertEqual(next.snapshot(at: next.duration).inventory.inShop, 0)
          if next != batch { XCTAssertNotEqual(next.orders.first?.guest, batch.orders.last?.guest) }
          for (a, b) in zip(next.orders, next.orders.dropFirst()) {
            XCTAssertNotEqual(a.guest, b.guest)
          }
        }
      }
    }
  }

  func testEverySelectableLengthAndAllTransferEvents() {
    for length in 1...120 {
      for seed: UInt64 in 0..<12 {
        let plan = MarketPlan(minutes: length, seed: seed)
        let total = plan.total
        XCTAssertEqual(total, length)
        XCTAssertEqual(plan.orders.last?.items, [.croissant])
        XCTAssertEqual(plan.orders.last?.delivery, plan.duration)
        var sold = 0
        for (i, order) in plan.orders.enumerated() {
          XCTAssertTrue((1...2).contains(order.items.count))
          if i > 0 {
            XCTAssertGreaterThanOrEqual(order.delivery - plan.orders[i - 1].delivery, 60)
          }
          XCTAssertGreaterThan(order.start, 0)
          for (j, loaf) in order.items.enumerated() {
            let during = plan.snapshot(at: order.grip(j)).inventory
            XCTAssertEqual(during.tongs, loaf)
            XCTAssertEqual(during.total, total)
            XCTAssertFalse(during.baskets.contains(where: { $0 < 0 }))
            let placed = plan.snapshot(at: order.place(j)).inventory
            XCTAssertNil(placed.tongs)
            XCTAssertEqual(placed.tray.count, j + 1)
            XCTAssertEqual(placed.total, total)
          }
          let payment = plan.snapshot(at: order.paid)
          XCTAssertEqual(payment.inventory.bag, order.items)
          XCTAssertEqual(payment.inventory.sold, sold)
          XCTAssertEqual(payment.service, .payment)
          let handing = plan.snapshot(at: order.delivery - 0.01)
          XCTAssertEqual(handing.service, .offering)
          XCTAssertEqual(handing.inventory.total, total)
          XCTAssertLessThan(handing.inventory.sold, total)
          sold += order.items.count
          XCTAssertEqual(order.delivery, Double(sold * 60))
          let handed = plan.snapshot(at: order.delivery)
          XCTAssertEqual(handed.inventory.sold, sold)
          XCTAssertEqual(handed.inventory.total, total)
        }
        let done = plan.snapshot(at: .infinity)
        XCTAssertEqual(done.service, .closed)
        XCTAssertEqual(done.inventory.inShop, 0)
        XCTAssertEqual(done.inventory.sold, total)
      }
    }
  }

  func testSnapshotsDoNotDependOnPriorFrames() throws {
    let plan = MarketPlan(minutes: 40, seed: 7)
    XCTAssertEqual(plan.stock, [13, 14, 13])
    let copy = try JSONDecoder().decode(MarketPlan.self, from: JSONEncoder().encode(plan))
    XCTAssertEqual(plan, copy)
    XCTAssertNotEqual(plan, MarketPlan(minutes: 40, seed: 8))
    for instant in [2399.0, 42, 751.1, 2222, 2400, 0, -42] {
      XCTAssertEqual(plan.snapshot(at: instant), copy.snapshot(at: instant))
    }
    XCTAssertEqual(plan.snapshot(at: 2399.99).inventory.sold, 39)
    XCTAssertEqual(plan.snapshot(at: 2400).inventory.sold, 40)
  }
}
