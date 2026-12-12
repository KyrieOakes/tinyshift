import XCTest

@testable import TinyShiftCore

final class MarketTests: XCTestCase {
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
