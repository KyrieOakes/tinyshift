import AVFoundation
import BakeryScene
import Foundation
import TinyShiftCore
import UserNotifications
import XCTest

@testable import TinyShift

/// Construct the real native notification objects without accessing the
/// notification center, requesting authorization, or delivering any test alerts.
final class ReminderTests: XCTestCase {
  private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

  func testBannerAndSoundHaveExactlyOneOwnerEvenWithPartialAuthorization() {
    for play in [true, false] {
      for status in [UNAuthorizationStatus.denied, .notDetermined, .provisional, .authorized] {
        for banner in [true, false] {
          for sound in [true, false] {
            let delivery = Reminder.Delivery(
              play: play, authorization: status, alerts: .enabled, style: banner ? .banner : .none,
              sounds: sound ? .enabled : .disabled)
            XCTAssertTrue(delivery.local.intersection(delivery.system).isEmpty)
            XCTAssertEqual(
              delivery.local.union(delivery.system), play ? [.banner, .sound] : [.banner])
            XCTAssertEqual(delivery.system.contains(.sound), status == .authorized && play && sound)
            XCTAssertEqual(delivery.system.contains(.banner), status == .authorized && banner)
          }
        }
      }
    }
    let silentVisuals = Reminder.Delivery(
      play: true, authorization: .authorized, alerts: .disabled, style: .alert, sounds: .enabled)
    XCTAssertEqual(silentVisuals.local, [.banner])
    XCTAssertEqual(silentVisuals.system, [.sound])
  }

  @MainActor func testNudgeIsSilentImmediateAndScopedToLocalDay() async {
    let day = Calendar.current.startOfDay(for: start)
    let note = Reminder.openingRequest(for: day)
    XCTAssertNil(note.trigger)
    XCTAssertNil(note.content.sound)
    XCTAssertEqual(Reminder.presentation(for: note), [.banner])
    XCTAssertTrue(note.content.title.contains("小柏"))
    XCTAssertTrue(note.content.body.contains("面包"))
    XCTAssertFalse(note.content.body.contains("学习"))
    XCTAssertFalse(note.content.body.contains("没卖"))
    XCTAssertTrue(note.content.userInfo.isEmpty)
    XCTAssertEqual(note.identifier, Reminder.openingKey(on: day))
    XCTAssertEqual(note.identifier, Reminder.openingRequest(for: day).identifier)
    XCTAssertNotEqual(note.identifier, Reminder.openingKey(on: day.addingTimeInterval(86400)))
  }

  @MainActor func testShortPCMChimeIsPlayableAndDistinctFromTheBakeryMix() throws {
    let url = try XCTUnwrap(SoundLibrary.completionURL)
    XCTAssertEqual(url.lastPathComponent, SoundLibrary.completionFile)
    XCTAssertEqual(url.pathExtension, "wav")
    let file = try AVAudioFile(forReading: url)
    XCTAssertEqual(file.fileFormat.channelCount, 1)
    XCTAssertEqual(file.fileFormat.sampleRate, 48_000)
    XCTAssertEqual(file.fileFormat.streamDescription.pointee.mFormatID, kAudioFormatLinearPCM)
    let duration = Double(file.length) / file.fileFormat.sampleRate
    XCTAssertTrue((1.5...3).contains(duration))
    let buffer = try XCTUnwrap(
      AVAudioPCMBuffer(
        pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
    try file.read(into: buffer)
    let samples = UnsafeBufferPointer(
      start: try XCTUnwrap(buffer.floatChannelData?[0]), count: Int(buffer.frameLength))
    let peak = samples.reduce(Float.zero) { max($0, abs($1)) }
    XCTAssertTrue((0.2...0.55).contains(peak))
    XCTAssertLessThan(abs(try XCTUnwrap(samples.first)), 0.001)
    XCTAssertLessThan(abs(try XCTUnwrap(samples.last)), 0.001)
    XCTAssertFalse(BakerySound.allCases.contains { SoundLibrary.url(for: $0) == url })
  }

  @MainActor func testOneCompletionPerRoundWithRemainingDurationAndOwnedSound() async throws {
    var session = Session(mode: .focus, market: .spring, minutes: 45, now: start, seed: 71)
    let note = try XCTUnwrap(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(11), sound: true))
    let trigger = try XCTUnwrap(note.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(trigger.timeInterval, 2689, accuracy: 0.0001)
    XCTAssertFalse(trigger.repeats)
    XCTAssertNotNil(note.content.sound)
    XCTAssertNotEqual(note.content.sound, UNNotificationSound.default)
    XCTAssertEqual(Reminder.presentation(for: note), [.banner, .sound])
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
    XCTAssertEqual(Reminder.presentation(for: second), [.banner])
    let adjusted = try XCTUnwrap(second.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(adjusted.timeInterval, 2679, accuracy: 0.0001)
    XCTAssertNil(
      Reminder.completionRequest(for: session, now: start.addingTimeInterval(2980), sound: true))
    let rest = Session(mode: .rest, market: .evening, minutes: 5, now: start, seed: 1)
    let restNote = try XCTUnwrap(Reminder.completionRequest(for: rest, now: start, sound: false))
    let restChime = try XCTUnwrap(Reminder.completionRequest(for: rest, now: start, sound: true))
    XCTAssertEqual(Reminder.presentation(for: restChime), [.banner, .sound])
    XCTAssertEqual(Reminder.presentation(for: restNote), [.banner])
    XCTAssertEqual(restNote.content.title, note.content.title)
    XCTAssertEqual(restNote.content.body, note.content.body)
    XCTAssertFalse(restNote.content.body.contains("卖出"))
    XCTAssertNotEqual(restNote.identifier, note.identifier)
  }
}
