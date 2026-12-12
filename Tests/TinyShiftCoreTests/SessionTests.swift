import XCTest

@testable import TinyShiftCore

final class SessionTests: XCTestCase {
  private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
  private func t(_ offset: Double) -> Date { start.addingTimeInterval(offset) }
  private func make(_ mode: Mode = .focus, _ minutes: Int = 1) -> Session {
    Session(mode: mode, market: .spring, minutes: minutes, now: start, seed: 42)
  }

  func testPausedDuringTransferAndRestored() throws {
    let initial = make()
    let order = try XCTUnwrap(initial.plan?.orders.last)
    for instant in [order.grip(0), order.pack, order.paid, order.offer] {
      var s = initial
      s.pause(at: t(instant))
      let elapsed = s.elapsed(at: t(instant))
      let paused = s.plan?.snapshot(at: elapsed)
      s.pause(at: t(instant + 10))
      XCTAssertNil(s.deadline)
      XCTAssertEqual(s.plan?.snapshot(at: s.elapsed(at: t(1000))), paused)
      s = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(s))
      XCTAssertTrue(s.paused)
      s.resume(at: t(instant + 100))
      s.resume(at: t(instant + 101))
      XCTAssertEqual(s.elapsed(at: t(159.5)), 59.5, accuracy: 0.001)
      XCTAssertTrue(s.advance(to: t(165)))
      XCTAssertEqual(s.targetReachedAt, t(160))
      XCTAssertNil(s.ended)
      XCTAssertTrue(s.isOvertime)
      XCTAssertFalse(s.advance(to: t(170)))
      XCTAssertNil(ShiftRecord(s))
      XCTAssertTrue(s.confirm(at: t(175)))
      XCTAssertEqual(s.ended, t(175))
      XCTAssertEqual(s.credited, 75, accuracy: 0.001)
      XCTAssertFalse(s.confirm(at: t(9000)))
      XCTAssertEqual(s.segments.count, 2)
    }
  }

  func testCountdownAndLatePause() {
    XCTAssertEqual(Session.countdown(0.01), "00:01")
    XCTAssertEqual(Session.countdown(-9), "00:00")
    XCTAssertEqual(Session.countdown(7200), "120:00")
    var focus = make()
    focus.pause(at: t(500))
    XCTAssertTrue(focus.isOvertime)
    XCTAssertEqual(focus.targetReachedAt, t(60))
    XCTAssertNil(focus.ended)
    XCTAssertNil(focus.deadline)
    var rest = make(.rest)
    XCTAssertNil(rest.plan)
    rest.advance(to: t(600))
    XCTAssertTrue(rest.completed)
    XCTAssertFalse(rest.isRunning)
    XCTAssertEqual(rest.ended, t(60))
    XCTAssertEqual(rest.elapsed(at: t(9000)), 60)
    XCTAssertNil(ShiftRecord(rest))
  }

  func testSavingAndCorruptFiles() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = ArchiveStore(url: folder.appendingPathComponent("history.json"))
    var archive = try store.read()
    var session = make()
    archive.store(session)
    try store.write(archive)
    XCTAssertEqual(try store.read().active, session)
    session.advance(to: t(300))
    archive.store(session)
    XCTAssertTrue(archive.records.isEmpty)
    session.confirm(at: t(301.25))
    archive.store(session)
    archive.store(session)
    XCTAssertEqual(archive.records.count, 1)
    archive.store(nil)
    try store.write(archive)
    XCTAssertEqual(try store.read(), archive)
    try Data("invalid".utf8).write(to: store.url)
    XCTAssertThrowsError(try store.read())
  }

  func testPracticeWeekAndRestExclusion() {
    var archive = Archive()
    var completed = make(.focus, 40)
    completed.advance(to: t(2400))
    completed.confirm(at: t(2400))
    var partial = Session(mode: .focus, market: .evening, minutes: 40, now: t(3000), seed: 11)
    partial.pause(at: t(3400))
    partial.resume(at: t(3500))
    partial.endEarly(at: t(3520))
    var rest = make(.rest, 10)
    rest.advance(to: t(600))
    for entry in [completed, partial, rest] { archive.store(entry) }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    let week = Week(containing: start, records: archive.records, calendar: cal)
    XCTAssertEqual(week.seconds, 47 * 60)
    XCTAssertEqual(week.loaves, 47)
    XCTAssertEqual(week.averageLoaves, 40)
    XCTAssertEqual(week.completions, 1)
    XCTAssertEqual(week.focusedDays, 1)
    XCTAssertEqual(week.meanCompleted, 40 * 60)
    XCTAssertEqual(week.days.reduce(0) { $0 + $1.partials }, 1)
    XCTAssertNil(Week(containing: t(604800), records: archive.records, calendar: cal).meanCompleted)
  }

  func testCrossingWeekAndDaylightSaving() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let day = try XCTUnwrap(
      cal.date(
        from: DateComponents(
          year: 2026, month: 3, day: 8,
          hour: 23, minute: 58)))
    var s = Session(mode: .focus, market: .evening, minutes: 5, now: day, seed: 7)
    s.advance(to: day.addingTimeInterval(300))
    s.confirm(at: day.addingTimeInterval(480))
    let records = [try XCTUnwrap(ShiftRecord(s))]
    let a = Week(containing: day, records: records, calendar: cal)
    let b = Week(containing: a.end, records: records, calendar: cal)
    XCTAssertEqual(a.days[6].interval.duration, 23 * 3600)
    XCTAssertEqual(a.seconds, 120)
    XCTAssertEqual(a.completions, 0)
    XCTAssertEqual(b.seconds, 360)
    XCTAssertEqual(a.loaves, 2)
    XCTAssertEqual(b.loaves, 6)
    XCTAssertEqual(b.completions, 1)
    XCTAssertEqual(b.meanCompleted, 480)
  }

  func testOvertimeSettlesExactlyOnceAtConfirmationIncludingPartialMinute() throws {
    var focus = make(.focus, 40)
    XCTAssertFalse(focus.confirm(at: t(90)))
    XCTAssertTrue(focus.advance(to: t(2400)))
    XCTAssertTrue(focus.isRunning)
    XCTAssertNil(ShiftRecord(focus))
    focus.pause(at: t(2450))
    XCTAssertTrue(focus.paused)
    XCTAssertEqual(focus.elapsed(at: t(6000)), 2450)
    let data = try JSONEncoder().encode(focus)
    focus = try JSONDecoder().decode(Session.self, from: data)
    focus.resume(at: t(6000))
    XCTAssertNil(focus.deadline)
    XCTAssertFalse(focus.advance(to: t(6129)))
    XCTAssertTrue(focus.confirm(at: t(6150.5)))
    XCTAssertFalse(focus.confirm(at: t(7200)))
    let record = try XCTUnwrap(ShiftRecord(focus))
    XCTAssertTrue(record.completed)
    XCTAssertEqual(record.planned, 2400)
    XCTAssertEqual(record.duration, 2600.5)
    XCTAssertEqual(record.ended, t(6150.5))
    XCTAssertEqual(focus.elapsed(at: t(9000)), 2600.5)
    XCTAssertEqual(Week(containing: start, records: [record]).loaves, 43)
  }

  func testFractionalEffortEarnsOnlyWholeLoavesAfterDailySum() {
    var archive = Archive()
    for i in [0, 30, 60] {
      var active = Session(mode: .focus, market: .spring, minutes: 1, now: t(Double(i)), seed: 81)
      active.endEarly(at: t(Double(i + 30)))
      archive.store(active)
      let week = Week(containing: start, records: archive.records)
      XCTAssertEqual(week.loaves, (i + 30) / 60)
      XCTAssertNil(week.averageLoaves)
      XCTAssertEqual(week.completions, 0)
    }
  }
}
