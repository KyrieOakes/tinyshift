import AppKit
import TinyShiftCore
import UserNotifications

/// No permission dialog at launch or during the sample. A real session schedules
/// a system alert so that completion does not depend on SpriteKit drawing a frame.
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
      let content = UNMutableNotificationContent()
      content.title = "小柏在面包房等你"
      content.body = "还有好多面包没卖呢。该学习啦，一起来开张吧！"
      let note = UNNotificationRequest(identifier: key, content: content, trigger: nil)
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
    guard let due = session.deadline else { return }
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
      if settings.authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        settings = await center.notificationSettings()
      }
      guard ticket == serial else { return }
      authorization = settings.authorizationStatus
      guard authorization == .authorized || authorization == .provisional else { return }
      let interval = due.timeIntervalSince(clock.now)
      guard interval > 0 else { return }
      let content = UNMutableNotificationContent()
      content.title = session.mode == .focus ? "面包卖完啦！" : "休息结束啦"
      content.body =
        session.mode == .focus
        ? "番茄和小柏卖出了 \(session.plan?.total ?? 0) 个面包。点这里回到面包房。"
        : "点这里回到面包房，下一步由你决定。"
      let soundEnabled = play && settings.soundSetting == .enabled
      if soundEnabled { content.sound = .default }
      let key = session.id.uuidString
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
      let request = UNNotificationRequest(identifier: key, content: content, trigger: trigger)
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
