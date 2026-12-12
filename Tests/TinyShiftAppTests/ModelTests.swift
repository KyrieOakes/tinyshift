import Foundation
import TinyShiftCore
import XCTest

@testable import TinyShift

final class ModelTests: XCTestCase {
  @MainActor
  final class TestDay {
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

  @MainActor func testBothModesChimeOnceAndShowBannerWithMutedShop() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.sound = true
    app.mix.music = false
    app.mix.effects = false
    app.mix.volume = 0
    var plays = 0
    app.reminder.playCompletion = { plays += 1 }
    for mode in [Mode.focus, .rest] {
      app.market = mode == .focus ? .evening : .spring
      app.notify = mode == .focus
      let before = plays
      app.start(mode)
      let id = try XCTUnwrap(app.session?.id)
      day.advance(15)
      app.togglePause()
      day.advance(9000)
      app.tick()
      XCTAssertNil(app.completionBanner)
      XCTAssertEqual(plays, before)
      app.togglePause()
      day.advance(Double(app.minutes(mode) * 60 - 16))
      app.tick()
      XCTAssertEqual(app.secondsLeft, 1)
      XCTAssertNil(app.completionBanner)
      XCTAssertEqual(plays, before)
      day.advance(1)
      app.tick()
      app.tick()
      app.togglePause()
      XCTAssertEqual(app.completionBanner, id)
      XCTAssertEqual(plays, before + 1)
      XCTAssertFalse(app.reminder.finish())
      app.handleNotification(id.uuidString)
      XCTAssertEqual(app.session?.id, id)
      XCTAssertTrue(app.records.isEmpty || mode == .rest)
      app.confirmCompletion()
      XCTAssertNil(app.session)
      XCTAssertNil(app.completionBanner)
      XCTAssertEqual(plays, before + 1)
    }
    XCTAssertEqual(plays, 2)
    XCTAssertEqual(app.records.count, 1)
  }

  @MainActor func testEarlyStopMuteAndRelaunchDoNotPlayOldAlerts() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    var plays = 0
    app.reminder.playCompletion = { plays += 1 }
    app.sound = true
    app.start(.rest)
    day.advance(10)
    app.askToStop()
    app.endEarly()
    day.advance(600)
    app.tick()
    XCTAssertNil(app.completionBanner)
    XCTAssertFalse(app.reminder.finish())
    app.sound = false
    app.start(.focus)
    day.advance(2400)
    app.tick()
    XCTAssertNotNil(app.completionBanner)
    let restored = day.create()
    restored.sound = true
    restored.reminder.playCompletion = { plays += 1 }
    restored.restore()
    XCTAssertTrue(restored.session?.isOvertime == true)
    XCTAssertNil(restored.completionBanner)
    XCTAssertEqual(plays, 0)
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

    app.tapLogo()
    app.enterDeveloperMode()
    app.requestTrial()
    XCTAssertTrue(app.preview)
    app.start(.focus)
    XCTAssertNil(app.session)
    app.endTrial()
    app.start(.focus)
    app.start(.rest)
    XCTAssertEqual(expanded, 1)
    let current = try XCTUnwrap(app.session?.id.uuidString)
    day.advance(2399.99)
    app.tick()
    XCTAssertEqual(app.secondsLeft, 1)
    XCTAssertEqual(app.sold, 39)
    XCTAssertTrue(app.records.isEmpty)
    day.advance(0.01)
    app.tick()
    app.tick()
    XCTAssertFalse(app.didFinish)
    XCTAssertTrue(app.session?.isOvertime == true)
    XCTAssertEqual(app.secondsLeft, 0)
    XCTAssertEqual(app.sold, 40)
    XCTAssertTrue(app.records.isEmpty)
    app.handleNotification(current)
    XCTAssertNotNil(app.session)
    XCTAssertTrue(app.records.isEmpty)
    day.advance(180)
    app.tick()
    XCTAssertEqual(app.sold, 43)
    XCTAssertEqual(app.extraSeconds, 180)
    app.confirmCompletion()
    app.confirmCompletion()
    app.handleNotification(current)
    XCTAssertTrue(app.didFinish)
    XCTAssertNil(app.session)
    XCTAssertEqual(collapsed, 1)
    XCTAssertEqual(revealed, 1)
    XCTAssertEqual(app.records.count, 1)
    XCTAssertEqual(app.records.first?.duration, 2580)
    XCTAssertEqual(app.todayLoaves, 43)
    app.start(.rest)
    app.handleNotification(current)
    XCTAssertEqual(app.session?.mode, .rest)
    XCTAssertNil(app.session?.plan)
    day.advance(601)
    app.tick()
    XCTAssertTrue(app.session?.completed == true)
    XCTAssertEqual(app.records.count, 1)
    app.confirmCompletion()
    XCTAssertNil(try day.store.read().active)
    XCTAssertEqual(try day.store.read().records.count, 1)
  }

  @MainActor func testClosingBannerAndClickingNotificationsNeverSettleOrLeaveRest() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    var reveals = 0
    app.revealWindow = { reveals += 1 }
    app.restMinutes = 1
    app.start(.rest)
    let id = try XCTUnwrap(app.session?.id)
    app.confirmCompletion()
    XCTAssertEqual(app.session?.id, id)
    day.advance(60)
    app.tick()
    let exact = app.session
    XCTAssertEqual(app.completionBanner, id)
    app.completionBanner = nil
    app.handleNotification(id.uuidString)
    day.advance(3600)
    app.tick()
    app.togglePause()
    XCTAssertEqual(app.session, exact)
    XCTAssertEqual(reveals, 1)
    XCTAssertEqual(app.elapsed, 60)
    XCTAssertEqual(app.secondsLeft, 0)
    XCTAssertEqual(app.extraSeconds, 0)
    XCTAssertEqual(app.sold, 0)
    XCTAssertNil(app.shopPlan)
    XCTAssertEqual(try day.store.read().active, exact)
    let restored = day.create()
    restored.restore()
    XCTAssertEqual(restored.session, exact)
    XCTAssertNil(restored.completionBanner)
    restored.confirmCompletion()
    XCTAssertNil(restored.session)
    XCTAssertTrue(restored.records.isEmpty)
    XCTAssertNil(try day.store.read().active)
  }

  @MainActor func testOvertimePauseAndConfirmationBetweenTicksUseTheActualClick() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.focusMinutes = 4
    app.start(.focus)
    let id = try XCTUnwrap(app.session?.id)
    day.advance(240)
    app.tick()
    app.completionBanner = nil
    app.handleNotification(id.uuidString)
    day.advance(59.9)
    app.togglePause()
    XCTAssertEqual(app.extraSeconds, 59)
    XCTAssertTrue(app.session?.paused == true)
    let batch = try XCTUnwrap(app.shopPlan)
    day.advance(300)
    let restored = day.create()
    restored.restore()
    XCTAssertEqual(restored.shopPlan, batch)
    XCTAssertNil(restored.completionBanner)
    XCTAssertEqual(restored.sold, 4)
    XCTAssertEqual(restored.extraSeconds, 59)
    restored.togglePause()
    day.advance(0.35)
    // No UI tick between the minute boundary and the user's click.
    restored.confirmCompletion()
    restored.confirmCompletion()
    XCTAssertNil(restored.session)
    XCTAssertEqual(restored.records.count, 1)
    let record = try XCTUnwrap(restored.records.first)
    XCTAssertEqual(record.id, id)
    XCTAssertEqual(record.planned, 240)
    XCTAssertTrue(record.completed)
    XCTAssertEqual(record.duration, 300.25, accuracy: 0.0001)
    XCTAssertEqual(restored.todayLoaves, 5)
    XCTAssertEqual(try day.store.read().records, restored.records)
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
    first.pace = .normal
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
    XCTAssertEqual(restored.pace, .normal)
    XCTAssertEqual(restored.market, .evening)
    XCTAssertEqual(restored.session?.plan?.snapshot(at: restored.elapsed), before)
    restored.handleNotification(id)
    XCTAssertTrue(restored.session?.paused == true)
    restored.togglePause()
    day.advance(7)
    let relaunched = day.create()
    relaunched.handleNotification(id)
    relaunched.restore()
    XCTAssertTrue(relaunched.session?.isOvertime == true)
    XCTAssertTrue(relaunched.records.isEmpty)
    relaunched.confirmCompletion()
    XCTAssertTrue(relaunched.didFinish)
    XCTAssertNil(relaunched.session)
    XCTAssertEqual(relaunched.records.count, 1)
    XCTAssertEqual(relaunched.records[0].duration, 60.81, accuracy: 0.0001)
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
    app.confirmCompletion()
    XCTAssertEqual(app.records.count, 1)
    XCTAssertFalse(app.save(reportIssue: false))
    XCTAssertEqual(try Data(contentsOf: day.store.url), bytes)
  }

  @MainActor func testExitCanRetryWithoutLosingCurrentOrExternalData() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.start(.focus)
    let original = try Data(contentsOf: day.store.url)
    let blocked = Data("unreadable".utf8)
    try blocked.write(to: day.store.url)
    day.advance(30)
    app.togglePause()
    XCTAssertNotNil(app.storageIssue)
    app.storageIssue = nil
    XCTAssertFalse(app.save(reportIssue: false))
    XCTAssertNil(app.storageIssue)
    XCTAssertEqual(try Data(contentsOf: day.store.url), blocked)
    try original.write(to: day.store.url)
    XCTAssertTrue(app.save(reportIssue: false))
    XCTAssertEqual(try day.store.read().active, app.session)
    XCTAssertEqual(try day.store.read().active?.credited, 30)
  }

  @MainActor func testExitCanRetryAnInitiallyUnreadableEmptyArchive() async throws {
    let day = TestDay()
    defer { day.clean() }
    try day.store.write(Archive())
    let empty = try Data(contentsOf: day.store.url)
    try Data("invalid".utf8).write(to: day.store.url)
    let app = day.create()
    app.start(.focus)
    XCTAssertFalse(app.save(reportIssue: false))
    var different = Archive()
    different.store(Session(mode: .rest, market: .spring, minutes: 5, now: day.date, seed: 1))
    try JSONEncoder().encode(different).write(to: day.store.url)
    XCTAssertFalse(app.save(reportIssue: false))
    XCTAssertEqual(try day.store.read(), different)
    try empty.write(to: day.store.url)
    XCTAssertTrue(app.save(reportIssue: false))
    XCTAssertEqual(try day.store.read().active, app.session)
  }

  @MainActor func testUpdateKeepsSalesSettingsAndPausedOrderAcrossTwoRestarts() async throws {
    let day = TestDay()
    defer { day.clean() }
    day.date = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day.date)!
    let first = day.create()
    first.focusMinutes = 45
    first.start(.focus)
    day.advance(45 * 60)
    first.tick()
    first.confirmCompletion()
    first.market = .evening
    first.focusMinutes = 35
    first.mix.effects = false
    first.start(.focus)
    day.advance(30)
    first.togglePause()
    let paused = try XCTUnwrap(first.session)
    let scene = try XCTUnwrap(paused.plan?.snapshot(at: 30))
    XCTAssertTrue(first.save(reportIssue: false))
    for _ in 1...2 {
      day.advance(120)
      let reopened = day.create()
      reopened.restore()
      XCTAssertEqual(reopened.session, paused)
      XCTAssertTrue(reopened.session?.paused == true)
      XCTAssertEqual(reopened.secondsLeft, 34 * 60 + 30)
      XCTAssertEqual(reopened.session?.plan?.snapshot(at: reopened.elapsed), scene)
      XCTAssertEqual(reopened.focusMinutes, 35)
      XCTAssertEqual(reopened.market, .evening)
      XCTAssertFalse(reopened.mix.effects)
      XCTAssertEqual(reopened.todayLoaves, 45)
      XCTAssertEqual(reopened.records.filter(\.completed).count, 1)
    }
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
    XCTAssertEqual(restored.records.count, 0)
    XCTAssertEqual(restored.extraSeconds, 200)
    day.advance(40)
    restored.confirmCompletion()
    let cleared = day.create()
    cleared.restore()
    XCTAssertNil(cleared.session)
    XCTAssertEqual(cleared.records.count, 1)
    XCTAssertEqual(cleared.records.first?.duration, 2640)
  }
}

extension ModelTests {
  @MainActor func testBreakBoardRequiresExplicitConsentAndCanOpenDuration() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.focusMinutes = 15
    app.restMinutes = 15
    app.start(.rest)
    XCTAssertNil(app.session)
    XCTAssertEqual(app.board, .longBreak)
    XCTAssertNil(try day.store.read().active)
    app.adjustBreak()
    XCTAssertEqual(app.editing, .rest)
    XCTAssertNil(app.board)
    app.restMinutes = 25
    app.editing = nil
    app.start(.rest)
    XCTAssertEqual(app.board, .longBreak)
    app.dismissBoard()
    XCTAssertNil(app.board)
    XCTAssertNil(app.session)
    app.start(.rest)
    app.confirmBoard()
    let first = try XCTUnwrap(app.session)
    XCTAssertEqual(first.mode, .rest)
    XCTAssertEqual(first.duration, 25 * 60)
    app.confirmBoard()
    XCTAssertEqual(app.session?.id, first.id)
    app.endEarly()
    app.restMinutes = 14
    app.start(.rest)
    XCTAssertEqual(app.session?.mode, .rest)
    XCTAssertNil(app.board)
    XCTAssertTrue(app.records.isEmpty)
  }

  @MainActor func testOpeningBoardIsDeferredUntilHomeAndTodayFirstLoafStopsIt() async throws {
    let day = TestDay()
    defer { day.clean() }
    day.date = Calendar.current.startOfDay(for: day.date).addingTimeInterval(8 * 3600)
    let app = day.create()
    app.notify = false
    app.startOpeningChecks()
    defer { app.stopOpeningChecks() }
    day.advance(1199)
    app.checkOpening()
    XCTAssertNil(app.board)
    app.page = .stats
    day.advance(1)
    app.checkOpening()
    XCTAssertNil(app.board)
    app.page = .home
    XCTAssertEqual(app.board, .opening)
    app.dismissBoard()
    app.checkOpening()
    XCTAssertNil(app.board)
    app.tapLogo()
    app.enterDeveloperMode()
    app.requestTrial()
    XCTAssertTrue(app.preview)
    day.advance(1200)
    app.checkOpening()
    XCTAssertNil(app.board)
    app.endTrial()
    XCTAssertEqual(app.board, .opening)
    app.focusMinutes = 45
    app.confirmBoard()
    XCTAssertEqual(app.session?.mode, .focus)
    day.advance(1200)
    app.togglePause()
    day.advance(3600)
    app.checkOpening()
    XCTAssertNil(app.board)
    let today = Calendar.current.startOfDay(for: day.date)
    app.handleNotification(Reminder.openingKey(on: today))
    XCTAssertTrue(app.session?.paused == true)
    app.togglePause()
    day.advance(1500)
    app.tick()
    XCTAssertEqual(app.sold, 45)
    app.confirmCompletion()
    XCTAssertEqual(Week(containing: day.date, records: app.records).loaves, 45)
    XCTAssertEqual(app.todayLoaves, 45)
    day.advance(2400)
    app.checkOpening()
    app.handleNotification(Reminder.openingKey(on: today))
    XCTAssertNil(app.board)
    let restart = day.create()
    restart.startOpeningChecks()
    XCTAssertEqual(restart.todayLoaves, 45)
    defer { restart.stopOpeningChecks() }
    day.advance(1200)
    restart.checkOpening()
    XCTAssertNil(restart.board)
    day.date = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: today))
    restart.checkOpening()
    XCTAssertEqual(restart.localDay, day.date)
    XCTAssertEqual(restart.todayLoaves, 0)
    restart.handleNotification(Reminder.openingKey(on: today))
    XCTAssertNil(restart.board)
    day.advance(1200)
    restart.checkOpening()
    XCTAssertEqual(restart.board, .opening)
  }

  @MainActor func testOpeningNotificationDoesNotInterruptRestOrStackUp() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    let today = Calendar.current.startOfDay(for: day.date)
    day.date = today.addingTimeInterval(3600)
    app.startOpeningChecks()
    defer { app.stopOpeningChecks() }
    let key = Reminder.openingKey(on: today)
    var revealed = 0
    app.revealWindow = { revealed += 1 }
    app.restMinutes = 30
    app.start(.rest)
    day.advance(1200)
    app.checkOpening()
    app.handleNotification(key)
    XCTAssertNil(app.board)
    XCTAssertEqual(app.session?.mode, .rest)
    XCTAssertEqual(revealed, 1)
    day.advance(600)
    app.tick()
    app.confirmCompletion()
    XCTAssertEqual(app.board, .opening)
    app.dismissBoard()
    app.page = .stats
    app.handleNotification(key)
    XCTAssertEqual(app.page, .home)
    XCTAssertEqual(app.board, .opening)
    app.openingReminders = false
    XCTAssertNil(app.board)
    day.advance(2400)
    app.checkOpening()
    app.handleNotification(key)
    XCTAssertEqual(revealed, 2)
    XCTAssertNil(app.board)
    app.openingReminders = true
    day.advance(1199)
    app.checkOpening()
    XCTAssertNil(app.board)
    day.advance(1)
    app.checkOpening()
    XCTAssertEqual(app.board, .opening)
  }

  @MainActor func testOpeningWaitsBehindTimeEditorAndBreakConsent() async {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.startOpeningChecks()
    defer { app.stopOpeningChecks() }
    app.focusMinutes = 5
    app.start(.rest)
    day.advance(1200)
    app.checkOpening()
    XCTAssertEqual(app.board, .longBreak)
    app.adjustBreak()
    XCTAssertNil(app.board)
    app.editing = nil
    XCTAssertEqual(app.board, .opening)
    app.dismissBoard()
    app.settingsOpen = true
    day.advance(1200)
    app.checkOpening()
    XCTAssertNil(app.board)
    app.settingsOpen = false
    XCTAssertEqual(app.board, .opening)
  }

  @MainActor func testOnlySupportedFrameRatesAreRestored() async {
    let day = TestDay()
    defer { day.clean() }
    XCTAssertEqual(PlaybackRate.allCases.map(\.rawValue), [4, 24])
    XCTAssertEqual(day.create().pace, .normal)
    for legacy in [8, 12, 0] {
      day.defaults.set(legacy, forKey: "pace")
      XCTAssertEqual(day.create().pace, .normal)
    }
    day.create().pace = .economy
    XCTAssertEqual(day.create().pace, .economy)
    XCTAssertEqual(day.create().pace.interval, 0.25)
    day.create().pace = .normal
    XCTAssertEqual(day.defaults.integer(forKey: "pace"), 24)
    XCTAssertEqual(day.create().pace.interval, 1.0 / 24.0)
  }
}
