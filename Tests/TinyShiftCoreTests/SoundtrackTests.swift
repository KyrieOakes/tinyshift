import TinyShiftCore
import XCTest

final class SoundtrackTests: XCTestCase {
  func testOnlyMusicDuringRest() {
    XCTAssertEqual(Soundtrack(market: .spring, plan: nil).music, .sugarSnow)
    XCTAssertEqual(Soundtrack(market: .evening, plan: nil).music, .lamplight)
    for market in Market.allCases {
      XCTAssertTrue(Soundtrack(market: market, plan: nil).cues.isEmpty)
    }
  }

  func testCuesFollowEveryHandoffWithoutRelyingOnFrameRate() {
    for duration in [1, 2, 5, 40, 120] {
      let plan = MarketPlan(minutes: duration, seed: UInt64(duration))
      let score = Soundtrack(market: .spring, plan: plan)
      let cues = score.cues
      XCTAssertEqual(score, Soundtrack(market: .spring, plan: plan))
      XCTAssertEqual(cues, Soundtrack(market: .evening, plan: plan).cues)
      XCTAssertTrue(zip(cues, cues.dropFirst()).allSatisfy { $0.at < $1.at })
      XCTAssertTrue(cues.allSatisfy { $0.at >= 0 && $0.at < plan.duration })
      func times(of sound: BakerySound) -> [Double] {
        cues.filter { $0.sound == sound }.map(\.at)
      }
      XCTAssertEqual(
        times(of: .tongs), plan.orders.flatMap { order in order.items.indices.map(order.grip) })
      XCTAssertEqual(
        times(of: .tray), plan.orders.flatMap { order in order.items.indices.map(order.place) })
      XCTAssertEqual(times(of: .coin), plan.orders.map(\.paid))
      XCTAssertEqual(times(of: .handOver).count, plan.orders.count)
      XCTAssertEqual(times(of: .paper).count, plan.orders.count)
      let voices = cues.filter { $0.sound.channel == .voices }
      XCTAssertTrue(zip(voices, voices.dropFirst()).allSatisfy { $1.at - $0.at >= 0.86 })
      if duration >= 40 {
        XCTAssertLessThan(voices.count, plan.orders.count * 2)
      }
    }
  }
}
