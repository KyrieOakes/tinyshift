import Foundation
import TinyShiftCore
import XCTest

@testable import TinyShift

final class ModelTests: XCTestCase {
  @MainActor
  private final class TestDay {
    let name = "TinyShift.Tests.\(UUID())"
    var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    var defaults: UserDefaults { UserDefaults(suiteName: name)! }
    var store: ArchiveStore {
      ArchiveStore(
        url: FileManager.default.temporaryDirectory
          .appendingPathComponent(name).appendingPathComponent("history.json"))
    }

    func advance(_ seconds: Double) { date.addTimeInterval(seconds) }
    func create() -> Model {
      let clock = SessionClock { MainActor.assumeIsolated { self.date } }
      let model = Model(defaults: defaults, store: store, allowSystemAlerts: false, clock: clock)
      model.sound = false
      return model
    }
    func clean() {
      defaults.removePersistentDomain(forName: name)
      try? FileManager.default.removeItem(at: store.url.deletingLastPathComponent())
    }
  }

  @MainActor func testManualSessionAndStaleNotification() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    XCTAssertEqual(app.market, .spring)
    XCTAssertEqual(app.focusMinutes, 40)
    XCTAssertEqual(app.restMinutes, 10)
    var expanded = 0
    var collapsed = 0
    var revealed = 0
    app.startWindow = { expanded += 1 }
    app.endWindow = { collapsed += 1 }
    app.revealWindow = { revealed += 1 }

    app.preview = true
    app.start(.focus)
    XCTAssertNil(app.session)
    app.preview = false
    app.start(.focus)
    app.start(.rest)
    XCTAssertEqual(expanded, 1)
    let current = try XCTUnwrap(app.session?.id.uuidString)
    day.advance(2399.99)
    app.tick()
    XCTAssertEqual(app.secondsLeft, 1)
    XCTAssertEqual(app.sold, 19)
    XCTAssertTrue(app.records.isEmpty)
    day.advance(10_000)
    app.tick()
    app.tick()
    XCTAssertTrue(app.didFinish == false && app.session?.completed == true)
    XCTAssertEqual(app.secondsLeft, 0)
    XCTAssertEqual(app.sold, 20)
    XCTAssertEqual(app.records.count, 1)
    XCTAssertEqual(app.records.first?.duration, 2400)
    app.handleNotification(current)
    app.handleNotification(current)
    XCTAssertTrue(app.didFinish)
    XCTAssertNil(app.session)
    XCTAssertEqual(collapsed, 1)
    XCTAssertEqual(revealed, 1)
    app.start(.rest)
    app.handleNotification(current)
    XCTAssertEqual(app.session?.mode, .rest)
    XCTAssertNil(app.session?.plan)
    day.advance(601)
    app.tick()
    XCTAssertTrue(app.session?.completed == true)
    XCTAssertEqual(app.records.count, 1)
    app.home()
    XCTAssertNil(try day.store.read().active)
    XCTAssertEqual(try day.store.read().records.count, 1)
  }

  @MainActor func testDismissStopRestoresOnlyAnOriginallyRunningSession() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.start(.focus)
    day.advance(360)
    app.askToStop()
    XCTAssertTrue(app.confirmingStop)
    XCTAssertTrue(app.session?.paused == true)
    day.advance(100)
    app.cancelStop()
    XCTAssertTrue(app.session?.isRunning == true)
    day.advance(60)
    app.togglePause()
    app.askToStop()
    day.advance(50)
    app.cancelStop()
    XCTAssertTrue(app.session?.paused == true)
    day.advance(80)
    app.askToStop()
    app.endEarly()
    XCTAssertEqual(app.records.count, 1)
    XCTAssertEqual(app.records[0].duration, 420)
    XCTAssertFalse(app.records[0].completed)
    XCTAssertNil(app.session)
    XCTAssertNil(try day.store.read().active)
    XCTAssertEqual(try day.store.read().records, app.records)
    XCTAssertFalse(app.didFinish)
  }

  @MainActor func testRestartKeepsTheOrderWhilePausedAndColdNotificationRecordsOnlyOnce()
    async throws
  {
    let day = TestDay()
    defer { day.clean() }
    let first = day.create()
    first.market = .evening
    first.focusMinutes = 1
    first.restMinutes = 20
    first.pace = 12
    first.start(.focus)
    let id = try XCTUnwrap(first.session?.id.uuidString)
    day.advance(53.81)
    first.togglePause()
    let before = first.session?.plan?.snapshot(at: first.elapsed)
    XCTAssertNotNil(before?.inventory.tongs)
    day.advance(3600)
    let restored = day.create()
    restored.restore()
    XCTAssertEqual(restored.session, first.session)
    XCTAssertEqual(restored.focusMinutes, 1)
    XCTAssertEqual(restored.restMinutes, 20)
    XCTAssertEqual(restored.pace, 12)
    XCTAssertEqual(restored.market, .evening)
    XCTAssertEqual(restored.session?.plan?.snapshot(at: restored.elapsed), before)
    restored.handleNotification(id)
    XCTAssertTrue(restored.session?.paused == true)
    restored.togglePause()
    day.advance(7)
    let relaunched = day.create()
    relaunched.handleNotification(id)
    relaunched.restore()
    XCTAssertTrue(relaunched.didFinish)
    XCTAssertNil(relaunched.session)
    XCTAssertEqual(relaunched.records.count, 1)
    XCTAssertEqual(relaunched.records[0].duration, 60, accuracy: 0.0001)
    let again = day.create()
    again.restore()
    XCTAssertNil(again.session)
    XCTAssertEqual(again.records.count, 1)
  }

  @MainActor func testUnreadableHistoryRemainsByteForByteIntact() async throws {
    let day = TestDay()
    defer { day.clean() }
    let bytes = Data("incomplete saved round".utf8)
    try day.store.write(Archive())
    try bytes.write(to: day.store.url)
    let app = day.create()
    XCTAssertNotNil(app.storageIssue)
    app.start(.focus)
    day.advance(2400)
    app.tick()
    app.home()
    XCTAssertEqual(app.records.count, 1)
    XCTAssertEqual(try Data(contentsOf: day.store.url), bytes)
  }

  @MainActor func testFinishedRoundSurvivesRelaunchUntilAcknowledged() async throws {
    let day = TestDay()
    defer { day.clean() }
    let session = day.create()
    session.start(.focus)
    day.advance(2600)
    session.tick()
    let restored = day.create()
    restored.restore()
    XCTAssertEqual(restored.session, session.session)
    XCTAssertEqual(restored.records, session.records)
    XCTAssertEqual(restored.records.count, 1)
    restored.home()
    let cleared = day.create()
    cleared.restore()
    XCTAssertNil(cleared.session)
    XCTAssertEqual(cleared.records.count, 1)
  }
}
