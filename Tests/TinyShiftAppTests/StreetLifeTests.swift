import Foundation
import TinyShiftCore
import XCTest

@testable import BakeryScene

final class StreetLifeTests: XCTestCase {
  func testMinuteOpensOnFriendsAndKeepsTheCounterFreeForTheOnlySale() {
    for market in Market.allCases {
      var before = 0
      var busy = 0
      var serving = 0
      var withPassers = 0
      for seed: UInt64 in 0..<32 {
        let plan = MarketPlan(minutes: 1, seed: seed)
        let buyer = Visit(plan: plan, index: 0, market: market)
        let street = StreetLife(plan: plan, market: market)
        let party = street.active(at: 0).filter { $0.lane == .near }
        XCTAssertEqual(party.count, 3)
        XCTAssertEqual(Set(party.map(\.neighbor)).count, party.count)
        XCTAssertNotEqual(party[0].neighbor, party[1].neighbor)
        XCTAssertEqual(party[0].rightward, party[1].rightward)
        XCTAssertEqual(party[0].walk.duration, party[1].walk.duration, accuracy: 0.00001)
        XCTAssertNotEqual(party[0].start, party[1].start)
        var seen = Set<Neighbor>()
        var lastSeen = 0.0
        var worstGap = 0.0
        var sawReply = false
        for time in stride(from: 0.0, to: 60, by: 0.25) {
          let active = street.active(at: time)
          let near = active.filter { $0.lane == .near }
          XCTAssertLessThanOrEqual(active.count, 6)
          XCTAssertEqual(active.count, Set(active.map(\.neighbor)).count)
          seen.formUnion(active.map(\.neighbor))
          if time >= buyer.entry { XCTAssertTrue(near.isEmpty) }
          if active.contains(where: { $0.receivesReply(at: time) }) {
            XCTAssertTrue(time < buyer.entry)
            sawReply = true
          }
          let passing = active.filter { person in
            let x = person.walk.sample(time - person.start).mark.point.x
            switch (market, person.lane) {
            case (.spring, .near): return (815...1585).contains(x)
            case (.spring, .far): return (820...1115).contains(x)
            case (.evening, .near): return (890...1585).contains(x)
            case (.evening, .far): return (1060...1585).contains(x)
            }
          }
          if time < buyer.entry {
            before += 1
            if passing.count >= 2 { busy += 1 }
            XCTAssertNil(buyer.leg(at: time))
            if !passing.isEmpty { lastSeen = time }
            worstGap = max(worstGap, time - lastSeen)
          } else {
            serving += 1
            if !passing.isEmpty { withPassers += 1 }
          }
        }
        XCTAssertEqual(seen.count, Neighbor.allCases.count)
        XCTAssertLessThanOrEqual(worstGap, 7.0, "Idle path in \(market), seed \(seed)")
        XCTAssertTrue(sawReply)
        XCTAssertEqual(plan.snapshot(at: 59.99).inventory.sold, 0)
        XCTAssertEqual(plan.snapshot(at: 60).inventory.sold, 1)
        XCTAssertTrue(street.active(at: 62).isEmpty)
      }
      XCTAssertGreaterThan(Double(busy) / Double(before), 0.80)
      XCTAssertGreaterThan(Double(withPassers) / Double(serving), 0.75)
    }
  }

  func testEveryoneFinishesTheirOwnWalkAcrossSeeksSalesAndBucketBoundaries() throws {
    for market in Market.allCases {
      for minutes in [1, 2, 6, 40, 120] {
        let plan = MarketPlan(minutes: minutes, seed: 329)
        let street = StreetLife(plan: plan, market: market)
        let saved = try JSONDecoder().decode(MarketPlan.self, from: JSONEncoder().encode(plan))
        let restored = StreetLife(plan: saved, market: market)
        var laterStart = [Neighbor: Double]()
        for time in stride(from: plan.duration, through: 0.0, by: -2.125) {
          let first = street.active(at: time)
          let second = restored.active(at: time)
          XCTAssertEqual(first.map(\.neighbor), second.map(\.neighbor))
          XCTAssertEqual(first.count, Set(first.map(\.neighbor)).count)
          XCTAssertLessThanOrEqual(first.count, 6)
          for (a, b) in zip(first, second) {
            XCTAssertEqual(a.start, b.start)
            XCTAssertEqual(a.end, b.end)
            XCTAssertEqual(
              a.walk.sample(time - a.start).mark.point, b.walk.sample(time - b.start).mark.point)
            let person = a.neighbor
            if let next = laterStart[person], next != a.start {
              XCTAssertGreaterThanOrEqual(next - a.end, 2.99999)
            }
            laterStart[person] = a.start
            let sameTrip: (Crossing) -> Bool = { $0.neighbor == person && $0.start == a.start }
            XCTAssertTrue(street.active(at: max(0, a.start)).contains(where: sameTrip))
            XCTAssertTrue(street.active(at: a.end - 0.001).contains(where: sameTrip))
            XCTAssertFalse(street.active(at: a.end + 0.001).contains(where: sameTrip))
            XCTAssertLessThanOrEqual(a.end, plan.duration + 1.2)
          }
        }
        for index in plan.orders.indices {
          let buyer = Visit(plan: plan, index: index, market: market)
          for t in [buyer.entry, buyer.atLine, buyer.atCounter, buyer.order.paid] {
            XCTAssertFalse(street.active(at: t).contains { $0.lane == .near })
          }
        }
      }
    }
  }

  func testLegsStayPlantedInBothDirectionsEvenOverTheBridge() {
    for market in Market.allCases {
      for lane in Crossing.Lane.allCases {
        for animal in Neighbor.allCases {
          for right in [true, false] {
            let route = Crossing(
              animal, market: market, lane: lane, rightward: right, start: 0,
              duration: 12, drift: 0)
            let walk = route.walk
            XCTAssertEqual(walk.duration, 12, accuracy: 0.00001)
            var last = walk.from.point.x
            for step in 0...walk.steps {
              let support = 1 - step % 2
              let a = walk.sample((Double(step) + 0.1) * walk.stepSeconds)
              let b = walk.sample((Double(step) + 0.5) * walk.stepSeconds)
              let c = walk.sample((Double(step) + 0.91) * walk.stepSeconds)
              XCTAssertEqual(a.feet[support].ground, c.feet[support].ground)
              XCTAssertEqual(b.feet[support].height, 0)
              XCTAssertGreaterThan(b.feet[step % 2].height, 0)
              XCTAssertGreaterThan((b.mark.point.x - last) * (right ? 1 : -1), 0)
              last = b.mark.point.x
            }
            if market == .evening, lane == .far {
              XCTAssertLessThan(
                walk.mark(at: Double(walk.steps) * (right ? 0.66 : 0.34)).point.y, 699)
            }
          }
        }
      }
    }
  }

  func testPrePromenadeSavesKeepTheirActualOrders() throws {
    let prior = MarketPlan(minutes: 40, seed: 629)
    let encoded = try JSONEncoder().encode(prior)
    var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    json.removeValue(forKey: "seed")
    let data = try JSONSerialization.data(withJSONObject: json)
    let restored = try JSONDecoder().decode(MarketPlan.self, from: data)
    XCTAssertEqual(restored.orders, prior.orders)
    XCTAssertEqual(restored.snapshot(at: 2400), prior.snapshot(at: 2400))
    XCTAssertFalse(StreetLife(plan: restored, market: .spring).active(at: 0).isEmpty)
  }
}
