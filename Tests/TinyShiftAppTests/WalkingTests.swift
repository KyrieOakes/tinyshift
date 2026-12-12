import Foundation
import TinyShiftCore
import XCTest

@testable import BakeryScene

final class WalkingTests: XCTestCase {
  func testEachVisitStaysVisibleEvenWhenTheNextOrderBegins() {
    for minutes in [1, 2, 3, 5, 20, 40, 45, 120] {
      for seed in 0..<12 {
        let plan = MarketPlan(minutes: minutes, seed: UInt64(seed))
        for market in Market.allCases {
          let visits = plan.orders.indices.map { Visit(plan: plan, index: $0, market: market) }
          XCTAssertEqual(visits.count, plan.orders.count)
          for (i, v) in visits.enumerated() {
            XCTAssertLessThan(v.entry, v.atLine)
            XCTAssertLessThan(v.atLine, v.stepUp)
            XCTAssertLessThan(v.stepUp, v.atCounter)
            XCTAssertLessThan(v.atCounter, v.order.start)
            XCTAssertLessThan(v.stepUp - v.atLine, 1.5)
            XCTAssertLessThanOrEqual(v.order.start - v.atCounter, 1.001)
            XCTAssertLessThan(v.order.delivery - v.entry, 25)
            XCTAssertEqual(v.leg(at: v.order.start), .counter)
            XCTAssertEqual(v.leg(at: v.order.delivery - 0.001), .counter)
            XCTAssertEqual(v.leg(at: v.order.delivery), .carrying)
            XCTAssertEqual(v.leg(at: v.gone - 0.001), .carrying)
            XCTAssertNil(v.leg(at: v.gone))
            XCTAssertGreaterThan(v.entrance.from.point.x, 1585 + 200)
            XCTAssertLessThan(v.exit.to.point.x, -250)
            XCTAssertEqual(v.entrance.to.point, v.approach.from.point)
            XCTAssertEqual(v.approach.to.point, v.exit.from.point)
            if i > 0 {
              XCTAssertLessThan(visits[i - 1].entry, v.entry)
              XCTAssertLessThan(visits[i - 1].stepUp, v.atLine)
              XCTAssertGreaterThan(v.stepUp, visits[i - 1].depart)
            }
          }
          let last = visits.last!
          let closing = plan.duration - 11
          XCTAssertEqual(visits.filter { $0.leg(at: closing) != nil }.map(\.index), [last.index])
          XCTAssertEqual(
            visits.filter { $0.leg(at: plan.duration) != nil }.map(\.index), [last.index])
          XCTAssertTrue(visits.allSatisfy { $0.leg(at: last.gone) == nil })
        }
      }
    }
  }

  func testNoShopperIsParkedOutsideForTheMinute() {
    var animals = Set<Guest>()
    for market in Market.allCases {
      for seed in 0..<32 {
        let minute = MarketPlan(minutes: 1, seed: UInt64(seed))
        let v = Visit(plan: minute, index: 0, market: market)
        animals.insert(v.order.guest)
        XCTAssertGreaterThan(v.entry, 37)
        XCTAssertNil(v.leg(at: 35))
        XCTAssertEqual(v.order.start, 50)
        XCTAssertEqual(v.stepUp - v.atLine, 1, accuracy: 0.001)
        XCTAssertEqual(v.order.start - v.atCounter, 0.75, accuracy: 0.001)
        XCTAssertEqual(v.gaze(during: .browsing, at: v.atLine + 0.4), .path)
        let clip = TrialClip(market: market, section: .last, guest: v.order.guest)
        XCTAssertEqual(clip.delivery, 60 - v.entry, accuracy: 0.001)
        XCTAssertEqual(minute.snapshot(at: 59.99).inventory.sold, 0)
        XCTAssertEqual(minute.snapshot(at: 60).inventory.sold, 1)
      }
    }
    XCTAssertEqual(animals, Set(Guest.allCases))
  }

  func testStreetTrialStartsBeforeTheBuyerAndReplaysACompleteMinute() {
    for market in Market.allCases {
      for guest in Guest.allCases {
        let trial = TrialClip(market: market, section: .minute, guest: guest)
        XCTAssertEqual(trial.guest, guest)
        XCTAssertEqual(trial.start, 0)
        XCTAssertEqual(trial.delivery, 60)
        XCTAssertEqual(trial.plan.total, 1)
        XCTAssertNil(trial.visit.leg(at: 35))
        XCTAssertEqual(trial.phase(0), "街坊散步")
        XCTAssertEqual(trial.phase(59.9), "递出纸袋")
        XCTAssertEqual(trial.phase(60), "带着面包离开")
        XCTAssertEqual(trial.phase(trial.length), "今日售罄")
        XCTAssertEqual(trial.plan.snapshot(at: 60).inventory.sold, 1)
        XCTAssertEqual(trial.plan.snapshot(at: trial.length).inventory.sold, 1)
        XCTAssertGreaterThan(trial.length, 60)
        XCTAssertLessThan(trial.length, 69)
      }
    }
  }

  func testPlantDoesNotSlideAndGaitIsContinuous() {
    for who in Guest.allCases {
      let a = Walk.Mark(point: CGPoint(x: 1840, y: 696), scale: 0.74)
      let b = Walk.Mark(point: CGPoint(x: 1116, y: 748), scale: 0.91)
      let walk = Walk(who, from: a, to: b)
      XCTAssertEqual(walk.sample(-1).mark.point, a.point)
      XCTAssertEqual(walk.sample(walk.duration + 1).mark.point, b.point)
      for k in 0...walk.steps {
        let time = Double(k) * walk.stepSeconds
        let stationary = 1 - k % 2
        let before = walk.sample(time + walk.stepSeconds * 0.05)
        let middle = walk.sample(time + walk.stepSeconds * 0.50)
        let after = walk.sample(time + walk.stepSeconds * 0.95)
        XCTAssertEqual(before.feet[stationary].ground, after.feet[stationary].ground)
        XCTAssertEqual(middle.feet[stationary].height, 0)
        XCTAssertGreaterThan(middle.feet[k % 2].height, 0)
        for i in 0...1 {
          let a = walk.sample(time - 0.00001).feet[i]
          let b = walk.sample(time + 0.00001).feet[i]
          XCTAssertEqual(a.ground.x, b.ground.x, accuracy: 0.01)
          XCTAssertEqual(a.ground.y, b.ground.y, accuracy: 0.01)
        }
      }
    }
  }

  func testAllTrialVariantsUseOneRealBuyerAndACompleteExit() {
    for market in Market.allCases {
      for guest in Guest.allCases {
        for last in [true, false] {
          let clip = TrialClip(market: market, section: last ? .last : .first, guest: guest)
          XCTAssertEqual(clip.guest, guest)
          XCTAssertTrue(clip.visit.stepUp >= clip.visit.atLine)
          XCTAssertEqual(clip.visit.order.items, [.croissant])
          XCTAssertLessThan(clip.pick, clip.delivery)
          XCTAssertLessThan(clip.delivery, clip.length)
          XCTAssertLessThan(clip.visit.gone - clip.visit.order.delivery, 8)
          XCTAssertNil(clip.visit.leg(at: clip.start + clip.length))
          XCTAssertEqual(
            clip.plan.snapshot(at: clip.start + clip.delivery).inventory.sold, last ? 40 : 1)
        }
      }
    }
  }
}

extension WalkingTests {
  func testCustomersOnlyLookUpAfterBothFeetStop() throws {
    for market in Market.allCases {
      for guest in Guest.allCases {
        let visit = TrialClip(market: market, section: .last, guest: guest).visit
        for rate in [4.0, 12.0] {
          for calm in [true, false] {
            var sawGreeting = false
            var lookedUpAtShop = false
            var lookedAtBag = false
            var lookedAhead = false
            for time in stride(from: visit.entry, to: visit.gone, by: 1 / rate) {
              let leg = try XCTUnwrap(visit.leg(at: time))
              let gaze = visit.gaze(during: leg, at: time, calm: calm)
              if time < visit.atCounter || time >= visit.depart {
                XCTAssertTrue(gaze == .path || gaze == .forward)
              }
              if time >= visit.atCounter && time < visit.order.start {
                if gaze == .greeting { sawGreeting = true }
                if gaze == .seller { lookedUpAtShop = true }
              }
              if time >= visit.depart {
                if gaze == .path { lookedAtBag = true }
                if gaze == .forward { lookedAhead = true }
              }
            }
            XCTAssertTrue(sawGreeting && lookedUpAtShop)
            XCTAssertTrue(lookedAhead)
            XCTAssertEqual(lookedAtBag, !calm)
          }
        }
      }
    }
  }
}
