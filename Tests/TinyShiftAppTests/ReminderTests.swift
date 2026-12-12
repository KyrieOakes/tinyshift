import Foundation
import TinyShiftCore
import UserNotifications
import XCTest

@testable import TinyShift

/// Construct the real native notification objects without accessing the
/// notification center, requesting authorization, or delivering any test alerts.
final class ReminderTests: XCTestCase {
  private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

  @MainActor func testNudgeIsSilentImmediateAndScopedToLocalDay() async {
    let day = Calendar.current.startOfDay(for: start)
    let note = Reminder.openingRequest(for: day)
    XCTAssertNil(note.trigger)
    XCTAssertNil(note.content.sound)
    XCTAssertTrue(note.content.title.contains("小柏"))
    XCTAssertTrue(note.content.body.contains("面包"))
    XCTAssertFalse(note.content.body.contains("学习"))
    XCTAssertFalse(note.content.body.contains("没卖"))
    XCTAssertTrue(note.content.userInfo.isEmpty)
    XCTAssertEqual(note.identifier, Reminder.openingKey(on: day))
    XCTAssertEqual(note.identifier, Reminder.openingRequest(for: day).identifier)
    XCTAssertNotEqual(note.identifier, Reminder.openingKey(on: day.addingTimeInterval(86400)))
  }

  @MainActor func testOneCompletionPerRoundWithRemainingDurationAndOwnedSound() async throws {
    var session = Session(mode: .focus, market: .spring, minutes: 45, now: start, seed: 71)
    let note = try XCTUnwrap(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(11), sound: true))
    let trigger = try XCTUnwrap(note.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(trigger.timeInterval, 2689, accuracy: 0.0001)
    XCTAssertFalse(trigger.repeats)
    XCTAssertNotNil(note.content.sound)
    XCTAssertFalse((note.content.title + note.content.body).contains("45"))
    XCTAssertTrue(note.content.userInfo.isEmpty)
    XCTAssertEqual(note.identifier, session.id.uuidString)
    XCTAssertFalse(note.identifier.hasPrefix(Reminder.openingPrefix))
    session.pause(at: start.addingTimeInterval(20))
    XCTAssertNil(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(30), sound: true))
    session.resume(at: start.addingTimeInterval(300))
    let second = try XCTUnwrap(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(301), sound: false))
    XCTAssertEqual(second.identifier, note.identifier)
    XCTAssertNil(second.content.sound)
    let adjusted = try XCTUnwrap(second.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(adjusted.timeInterval, 2679, accuracy: 0.0001)
    XCTAssertNil(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(2980), sound: true))
    let rest = Session(mode: .rest, market: .evening, minutes: 5, now: start, seed: 1)
    let restNote = try XCTUnwrap(Reminder.completionRequest(for: rest, now: start, sound: false))
    XCTAssertEqual(restNote.content.title, note.content.title)
    XCTAssertEqual(restNote.content.body, note.content.body)
    XCTAssertFalse(restNote.content.body.contains("卖出"))
    XCTAssertNotEqual(restNote.identifier, note.identifier)
  }
}
