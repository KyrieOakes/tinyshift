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
      for order in plan.orders {
        XCTAssertFalse(cues.contains { abs($0.at - order.paid) < 0.50 }, "Keep payment quiet")
      }
      XCTAssertEqual(times(of: .handOver).count, plan.orders.count)
      XCTAssertEqual(times(of: .paper).count, plan.orders.count)
      XCTAssertTrue(cues.allSatisfy { $0.sound.channel == .effects })
      XCTAssertEqual(cues.count, 2 * plan.total + 2 * plan.orders.count)
      XCTAssertEqual(cues.first?.at, plan.orders[0].grip(0))
    }
  }

  func testJustMusicAndCounterEffects() {
    XCTAssertEqual(SoundChannel.allCases, [.music, .effects])
    XCTAssertEqual(
      Set(BakerySound.allCases.filter { $0.channel == .effects }),
      [.tongs, .tray, .paper, .handOver])
  }

  func testPlaylistChoicesHaveUniqueNamesAndNeverChangeOrders() {
    let choices = BakerySound.playlist
    XCTAssertEqual(
      choices, [.sugarSnow, .lamplight, .morningPages, .wheatPath, .cornerLatte, .cloudDrift])
    XCTAssertEqual(Set(choices.compactMap { $0.musicInfo?.title }).count, choices.count)
    XCTAssertEqual(choices.compactMap { $0.musicInfo?.cover }, Array(0..<6))
    let plan = MarketPlan(minutes: 40, seed: 11)
    for market in Market.allCases {
      let original = Soundtrack(market: market, plan: plan)
      XCTAssertEqual(Soundtrack(market: market, plan: plan, track: .tongs), original)
      for song in choices {
        let changed = Soundtrack(market: market, plan: plan, track: song)
        XCTAssertEqual(changed.music, song)
        XCTAssertEqual(changed.cues, original.cues)
        XCTAssertTrue(Soundtrack(market: market, plan: nil, track: song).cues.isEmpty)
        XCTAssertFalse(song.musicInfo?.style.isEmpty ?? true)
      }
    }
  }
}
