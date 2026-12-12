import Foundation
import TinyShiftCore
import XCTest

final class OpeningBellTests: XCTestCase {
  private var date: Date { Date(timeIntervalSinceReferenceDate: 800_000_000) }

  func testOnlyOncePerTwentyMinutesAndNoBacklogAfterWake() {
    var bell = OpeningBell()
    func evaluate(_ elapsed: Double) -> Bool {
      bell.evaluate(
        at: date.addingTimeInterval(elapsed), enabled: true, studying: false, hasSales: false)
    }
    XCTAssertFalse(evaluate(0))
    XCTAssertEqual(bell.next, date.addingTimeInterval(1200))
    XCTAssertFalse(evaluate(1199.9))
    XCTAssertTrue(evaluate(1200))
    XCTAssertFalse(evaluate(1200))
    XCTAssertTrue(evaluate(2400))
    XCTAssertTrue(evaluate(24_000))
    XCTAssertFalse(evaluate(24_001))
    XCTAssertEqual(bell.next, date.addingTimeInterval(25_200))
  }

  func testDisableAndStudySuspendTheTimerUntilANewInterval() {
    var bell = OpeningBell()
    for pauseByStudy in [false, true] {
      XCTAssertFalse(bell.evaluate(at: date, enabled: true, studying: false, hasSales: false))
      XCTAssertFalse(
        bell.evaluate(
          at: date.addingTimeInterval(1200), enabled: pauseByStudy, studying: pauseByStudy,
          hasSales: false))
      XCTAssertNil(bell.next)
      XCTAssertFalse(
        bell.evaluate(
          at: date.addingTimeInterval(1400), enabled: true, studying: false, hasSales: false))
      XCTAssertEqual(bell.next, date.addingTimeInterval(2600))
      bell = OpeningBell()
    }
  }

  func testFirstSaleSkipsRemainingDayIncludingDSTChange() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let now = try XCTUnwrap(
      calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 0, minute: 2)))
    let tomorrow = try XCTUnwrap(
      calendar.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 0)))
    var bell = OpeningBell()
    XCTAssertFalse(
      bell.evaluate(at: now, enabled: true, studying: false, hasSales: true, calendar: calendar))
    XCTAssertEqual(bell.next, tomorrow.addingTimeInterval(1200))
    XCTAssertFalse(
      bell.evaluate(
        at: tomorrow, enabled: true, studying: false, hasSales: false, calendar: calendar))
    XCTAssertFalse(
      bell.evaluate(
        at: tomorrow.addingTimeInterval(1199), enabled: true, studying: false, hasSales: false,
        calendar: calendar))
    XCTAssertTrue(
      bell.evaluate(
        at: tomorrow.addingTimeInterval(1200), enabled: true, studying: false, hasSales: false,
        calendar: calendar))
  }
}
