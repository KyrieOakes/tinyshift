import AppKit
import TinyShiftCore
import UserNotifications

/// Completion is scheduled with macOS when a real timer starts. Opening nudges
/// are delivered immediately, only while the app is running and still eligible.
@MainActor final class Reminder: NSObject, UNUserNotificationCenterDelegate {
  private let center: UNUserNotificationCenter?
  private var ticket: UUID?
  private var scheduled: String?
  var tapped: ((String) -> Void)?
  private var ownsSound = false
  private var wantsSound = true
  private var openingTicket: UUID?
  private var lastOpening: String?
  nonisolated static let openingPrefix = "TinyShift.shop."
  nonisolated static func openingKey(on day: Date) -> String {
    openingPrefix + String(Int(day.timeIntervalSinceReferenceDate))
  }
  @Published var authorization: UNAuthorizationStatus = .notDetermined

  init(enabled: Bool) {
    center =
      enabled && Bundle.main.bundleURL.pathExtension == "app"
      ? UNUserNotificationCenter.current() : nil
    super.init()
    center?.delegate = self
  }

  static func openingRequest(for day: Date) -> UNNotificationRequest {
    let content = UNMutableNotificationContent()
    content.title = "小柏在面包房等你"
    content.body = "面包房开门啦，来和小柏打个招呼吧。"
    return UNNotificationRequest(identifier: openingKey(on: day), content: content, trigger: nil)
  }

  static func completionRequest(for session: Session, now: Date, sound: Bool)
    -> UNNotificationRequest?
  {
    // Recompute after the asynchronous permission prompt. It may have stayed
    // onscreen for most or all of a short session.
    guard let due = session.deadline, due > now else { return nil }
    let content = UNMutableNotificationContent()
    // Notification previews can appear on a locked screen or a shared display.
    // Keep the mode, elapsed minutes and sales exclusively in the app.
    content.title = "这一轮结束啦"
    content.body = "番茄和小柏在等你，点这里回到面包房。"
    if sound { content.sound = .default }
    let trigger = UNTimeIntervalNotificationTrigger(
      timeInterval: due.timeIntervalSince(now), repeats: false)
    return UNNotificationRequest(
      identifier: session.id.uuidString, content: content, trigger: trigger)
  }

  func clearOpening() {
    openingTicket = nil
    guard let key = lastOpening else { return }
    center?.removePendingNotificationRequests(withIdentifiers: [key])
    center?.removeDeliveredNotifications(withIdentifiers: [key])
    lastOpening = nil
  }

  /// Daily reminders are silent banners. Post only when due while the app is running.
  func postOpening(on day: Date) {
    guard let center else { return }
    clearOpening()
    let serial = UUID()
    openingTicket = serial
    let key = Self.openingKey(on: day)
    lastOpening = key
    Task {
      var settings = await center.notificationSettings()
      guard openingTicket == serial else { return }
      if settings.authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        settings = await center.notificationSettings()
      }
      guard openingTicket == serial else { return }
      authorization = settings.authorizationStatus
      guard authorization == .authorized || authorization == .provisional else { return }
      let note = Self.openingRequest(for: day)
      try? await center.add(note)
      if lastOpening != key {
        center.removePendingNotificationRequests(withIdentifiers: [key])
        center.removeDeliveredNotifications(withIdentifiers: [key])
      }
    }
  }

  func cancel(id: UUID) {
    ticket = nil
    ownsSound = false
    let key = id.uuidString
    center?.removePendingNotificationRequests(withIdentifiers: [key])
    center?.removeDeliveredNotifications(withIdentifiers: [key])
    scheduled = nil
  }

  func updateStatus() async {
    if let center { authorization = await center.notificationSettings().authorizationStatus }
  }

  func arm(_ session: Session, notify: Bool, play: Bool, clock: SessionClock) {
    guard session.isRunning else { return }
    let serial = UUID()
    ticket = serial
    scheduled = session.id.uuidString
    wantsSound = play
    ownsSound = false
    guard let center else { return }
    guard notify else {
      center.removePendingNotificationRequests(withIdentifiers: [session.id.uuidString])
      return
    }
    Task {
      var settings = await center.notificationSettings()
      guard ticket == serial else { return }
      if settings.authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        settings = await center.notificationSettings()
      }
      guard ticket == serial else { return }
      authorization = settings.authorizationStatus
      guard authorization == .authorized || authorization == .provisional else { return }
      let soundEnabled = play && settings.soundSetting == .enabled
      guard let request = Self.completionRequest(for: session, now: clock.now, sound: soundEnabled)
      else { return }
      let key = request.identifier
      do {
        try await center.add(request)
        if ticket == serial {
          ownsSound = soundEnabled
        } else if scheduled != key {
          center.removePendingNotificationRequests(withIdentifiers: [key])
        }
      } catch {
        if ticket == serial { ownsSound = false }
      }
    }
  }

  func finish() {
    ticket = nil
    if wantsSound && !ownsSound { NSSound(named: "Glass")?.play() }
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completion(
      notification.request.identifier.hasPrefix(Self.openingPrefix) ? [.banner] : [.banner, .sound])
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completion: @escaping () -> Void
  ) {
    let key = response.notification.request.identifier
    Task { @MainActor [weak self] in self?.tapped?(key) }
    completion()
  }
}
