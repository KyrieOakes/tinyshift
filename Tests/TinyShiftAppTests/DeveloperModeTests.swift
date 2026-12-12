import Foundation
import TinyShiftCore
import XCTest

@testable import TinyShift

final class DeveloperModeTests: XCTestCase {
  typealias TestDay = ModelTests.TestDay

  @MainActor private func unlock(_ app: Model) {
    app.tapLogo()
    XCTAssertEqual(app.developerPanel, .enter)
    app.enterDeveloperMode()
    XCTAssertEqual(app.developerPanel, .tools)
    XCTAssertTrue(app.developerMode)
  }

  @MainActor private func finishMinute(_ app: Model, _ day: TestDay) {
    app.focusMinutes = 1
    app.start(.focus)
    day.advance(60)
    app.tick()
    app.confirmCompletion()
    XCTAssertNil(app.session)
  }

  @MainActor func testLockedTrialNeedsLogoAndConsentAndNeverPersists() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    app.enterDeveloperMode()
    app.askToClearAll()
    XCTAssertFalse(app.developerMode)
    app.requestTrial()
    XCTAssertEqual(app.developerPanel, .trialHint)
    app.enterDeveloperMode()
    app.tapLogo()
    app.start(.focus)
    XCTAssertNil(app.session)
    XCTAssertFalse(app.preview)
    XCTAssertFalse(app.developerMode)
    app.dismissDeveloperPanel()
    app.tapLogo()
    app.dismissDeveloperPanel()
    XCTAssertFalse(app.developerMode)
    unlock(app)
    app.requestTrial()
    XCTAssertTrue(app.preview)
    XCTAssertNil(app.developerPanel)
    app.askToClearAll()
    app.confirmClear(.all)
    XCTAssertTrue(app.preview)
    app.endTrial()
    XCTAssertTrue(app.developerMode)
    app.tapLogo()
    XCTAssertEqual(app.developerPanel, .tools)
    app.dismissDeveloperPanel()
    app.requestTrial()
    XCTAssertTrue(app.preview)
    XCTAssertFalse(day.create().developerMode)
    app.closeDeveloperMode()
    XCTAssertFalse(app.preview)
    XCTAssertFalse(app.developerMode)
    app.requestTrial()
    XCTAssertEqual(app.developerPanel, .trialHint)
    XCTAssertTrue(app.records.isEmpty)
    XCTAssertFalse(FileManager.default.fileExists(atPath: day.store.url.path))
  }

  @MainActor func testNoResetDuringSessionWhilePausedOrBeforeRestoring() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    unlock(app)
    app.dismissDeveloperPanel()
    app.start(.focus)
    day.advance(90)
    app.togglePause()
    let active = try XCTUnwrap(app.session)
    let second = day.create()
    for candidate in [app, second] {
      candidate.tapLogo()
      candidate.requestTrial()
      candidate.askToClearAll()
      candidate.confirmClear(.all)
      XCTAssertNil(candidate.developerPanel)
      XCTAssertFalse(candidate.preview)
    }
    app.closeDeveloperMode()
    XCTAssertEqual(app.session, active)
    XCTAssertEqual(try day.store.read().active, active)
    app.endEarly()
    XCTAssertEqual(app.records.first?.duration, 90)
  }

  @MainActor func testClearingTodayKeepsEarlierMinutesPreferencesAndRestartsReminder() async throws
  {
    let day = TestDay()
    defer { day.clean() }
    let today = Calendar.current.startOfDay(for: day.date)
    day.date = today.addingTimeInterval(-90)
    let app = day.create()
    app.notify = false
    app.market = .evening
    app.mix.track = .cornerLatte
    app.start(.focus)
    day.advance(130)
    app.endEarly()
    day.advance(1)
    finishMinute(app, day)
    XCTAssertEqual(app.todayLoaves, 1)
    app.startOpeningChecks()
    defer { app.stopOpeningChecks() }
    unlock(app)
    app.askToClearToday()
    let scope = Model.ClearScope.today(
      try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: today)))
    XCTAssertEqual(app.developerPanel, .confirm(scope))
    app.confirmClear(.all)
    XCTAssertEqual(app.todayLoaves, 1)
    app.dismissDeveloperPanel()
    XCTAssertEqual(app.developerPanel, .tools)
    app.confirmClear(scope)
    XCTAssertEqual(try day.store.read().records.count, 2)
    app.askToClearToday()
    app.confirmClear(scope)
    XCTAssertEqual(app.developerPanel, .cleared(scope))
    XCTAssertTrue(app.developerMode)
    XCTAssertEqual(app.todayLoaves, 0)
    XCTAssertEqual(app.sold, 0)
    XCTAssertFalse(app.didFinish)
    XCTAssertEqual(app.records.count, 1)
    XCTAssertEqual(app.records[0].duration, 90)
    XCTAssertNil(app.records[0].ended)
    let again = day.create()
    XCTAssertEqual(again.records, app.records)
    XCTAssertEqual(again.market, .evening)
    XCTAssertEqual(again.mix.track, .cornerLatte)
    XCTAssertEqual(again.focusMinutes, 1)
    XCTAssertFalse(again.notify)
    app.dismissDeveloperPanel()
    day.advance(1199)
    app.checkOpening()
    XCTAssertNil(app.board)
    day.advance(1)
    app.checkOpening()
    XCTAssertEqual(app.board, .opening)
  }

  @MainActor func testClearAllOnlyAfterConfirmationRestoresDefaultsAndCannotBeReplayed()
    async throws
  {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    let defaults = day.defaults
    defaults.set("keep", forKey: "otherFeature")
    finishMinute(app, day)
    app.market = .evening
    app.focusMinutes = 26
    app.restMinutes = 6
    app.mix.track = .cloudDrift
    app.mix.music = false
    app.mix.volume = 0.41
    app.mix.toggleMute()
    app.autoExpand = false
    app.calm = true
    app.pace = .economy
    app.notify = false
    app.openingReminders = false
    let original = try Data(contentsOf: day.store.url)
    unlock(app)
    app.askToClearAll()
    XCTAssertEqual(app.developerPanel, .confirm(.all))
    app.dismissDeveloperPanel()
    app.confirmClear(.all)
    XCTAssertEqual(try Data(contentsOf: day.store.url), original)
    XCTAssertEqual(app.mix.track, .cloudDrift)
    app.askToClearAll()
    app.confirmClear(.all)
    XCTAssertEqual(app.developerPanel, .cleared(.all))
    XCTAssertFalse(app.developerMode)
    XCTAssertFalse(app.didFinish)
    XCTAssertFalse(app.preview)
    XCTAssertEqual(app.todayLoaves, 0)
    XCTAssertEqual(try day.store.read(), Archive())
    XCTAssertEqual(defaults.string(forKey: "otherFeature"), "keep")
    XCTAssertEqual(
      Set(defaults.persistentDomain(forName: day.name)?.keys.map { $0 } ?? []), ["otherFeature"])
    let reopened = Model(defaults: defaults, store: day.store, allowSystemAlerts: false)
    for candidate in [app, reopened] {
      XCTAssertEqual(candidate.market, .spring)
      XCTAssertEqual(candidate.focusMinutes, 40)
      XCTAssertEqual(candidate.restMinutes, 10)
      XCTAssertTrue(
        candidate.autoExpand && candidate.notify && candidate.sound && candidate.openingReminders)
      XCTAssertEqual(candidate.pace, .normal)
      XCTAssertFalse(candidate.calm)
      XCTAssertEqual(candidate.mix, SoundMix())
      XCTAssertTrue(candidate.records.isEmpty)
    }
    app.dismissDeveloperPanel()
    app.sound = false
    finishMinute(app, day)
    app.confirmClear(.all)
    XCTAssertEqual(try day.store.read().records.count, 1)
  }

  @MainActor func testStaleDayAndForeignWritesNeverConfirmAReset() async throws {
    let day = TestDay()
    defer { day.clean() }
    let app = day.create()
    finishMinute(app, day)
    app.mix.track = .wheatPath
    unlock(app)
    app.askToClearToday()
    let date = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: day.date))
    day.date = date.end
    app.confirmClear(.today(date))
    XCTAssertNotNil(app.storageIssue)
    XCTAssertEqual(app.developerPanel, .tools)
    XCTAssertEqual(app.records.count, 1)
    app.storageIssue = nil
    app.askToClearAll()
    let second = day.create()
    finishMinute(second, day)
    let changed = try Data(contentsOf: day.store.url)
    app.confirmClear(.all)
    XCTAssertNotNil(app.storageIssue)
    XCTAssertEqual(app.mix.track, .wheatPath)
    XCTAssertEqual(app.records.count, 1)
    app.save()
    XCTAssertEqual(try Data(contentsOf: day.store.url), changed)
    XCTAssertEqual(try day.store.read().records.count, 2)
  }

  @MainActor func testUnreadableHistoryIsRetainedAndOpeningAlertWaitsForThePanel() async throws {
    let day = TestDay()
    defer { day.clean() }
    try day.store.write(Archive())
    let corrupt = Data("invalid archive".utf8)
    try corrupt.write(to: day.store.url)
    let app = day.create()
    XCTAssertNotNil(app.storageIssue)
    app.storageIssue = nil
    app.notify = false
    app.startOpeningChecks()
    defer { app.stopOpeningChecks() }
    unlock(app)
    app.askToClearAll()
    day.advance(1200)
    app.checkOpening()
    XCTAssertNil(app.board)
    XCTAssertEqual(app.developerPanel, .confirm(.all))
    app.confirmClear(.all)
    XCTAssertNotNil(app.storageIssue)
    XCTAssertFalse(app.notify)
    XCTAssertEqual(try Data(contentsOf: day.store.url), corrupt)
    app.storageIssue = nil
    app.closeDeveloperMode()
    XCTAssertEqual(app.board, .opening)
  }
}
