import AVFoundation
import AppKit
import BakeryScene
import TinyShiftCore
import UserNotifications

/// Kept alive across view changes. Stopping the bakery mix must not stop this cue.
@MainActor private final class CompletionTone {
  private var player: AVAudioPlayer?

  func play() {
    if player == nil, let url = SoundLibrary.completionURL {
      player = try? AVAudioPlayer(contentsOf: url)
    }
    player?.currentTime = 0
    if player?.play() != true { NSSound(named: "Glass")?.play() }
  }
}

/// Completion is scheduled with macOS when a real timer starts. Opening nudges
/// are delivered immediately, only while the app is running and still eligible.
@MainActor final class Reminder: NSObject, UNUserNotificationCenterDelegate {
  private let center: UNUserNotificationCenter?
  private var ticket: UUID?
  private var scheduled: String?
  var tapped: ((String) -> Void)?
  var playCompletion: () -> Void = CompletionTone().play
  private var localPresentation: UNNotificationPresentationOptions = []
  private var openingTicket: UUID?
  private var lastOpening: String?
  nonisolated static let openingPrefix = "TinyShift.shop."
  nonisolated static func openingKey(on day: Date) -> String {
    openingPrefix + String(Int(day.timeIntervalSinceReferenceDate))
  }
  @Published var authorization: UNAuthorizationStatus = .notDetermined
  var supportsSystemAlerts: Bool { center != nil }

  /// A notification may be allowed to deliver only one of the two channels.
  struct Delivery {
    let system: UNNotificationPresentationOptions
    let local: UNNotificationPresentationOptions

    init(
      play: Bool, authorization: UNAuthorizationStatus = .notDetermined,
      alerts: UNNotificationSetting = .disabled, style: UNAlertStyle = .none,
      sounds: UNNotificationSetting = .disabled
    ) {
      var permitted: UNNotificationPresentationOptions = []
      if authorization == .authorized {
        if alerts == .enabled && style != .none { permitted.insert(.banner) }
        if sounds == .enabled && play { permitted.insert(.sound) }
      }
      let requested: UNNotificationPresentationOptions = play ? [.banner, .sound] : [.banner]
      system = permitted
      local = requested.subtracting(permitted)
    }
  }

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
    content.title = "时间到啦"
    content.body = "番茄和小柏在等你，回到面包房点「确定」吧。"
    if sound {
      let name = UNNotificationSoundName(rawValue: SoundLibrary.completionFile)
      content.sound = UNNotificationSound(named: name)
    }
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

  /// Clear this app's notices only. Never request or change macOS authorization.
  func reset() {
    ticket = nil
    scheduled = nil
    localPresentation = []
    clearOpening()
    center?.removeAllPendingNotificationRequests()
    center?.removeAllDeliveredNotifications()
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
    localPresentation = []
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
    localPresentation = Delivery(play: play).local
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
      let delivery = Delivery(
        play: play, authorization: authorization, alerts: settings.alertSetting,
        style: settings.alertStyle, sounds: settings.soundSetting)
      guard
        let request = Self.completionRequest(
          for: session, now: clock.now, sound: delivery.system.contains(.sound))
      else { return }
      let key = request.identifier
      do { try await center.add(request) } catch { return }
      if ticket == serial {
        // Only hand off channels that macOS can deliver, after scheduling succeeded.
        localPresentation = delivery.local
      } else if scheduled != key || ticket == nil {
        center.removePendingNotificationRequests(withIdentifiers: [key])
      }
    }
  }

  /// Consume this round once. The caller shows a banner for any unscheduled visual alert.
  func finish() -> Bool {
    guard ticket != nil else { return false }
    ticket = nil
    if localPresentation.contains(.sound) { playCompletion() }
    return localPresentation.contains(.banner)
  }

  nonisolated static func presentation(for request: UNNotificationRequest)
    -> UNNotificationPresentationOptions
  {
    request.content.sound == nil ? [.banner] : [.banner, .sound]
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completion(Self.presentation(for: notification.request))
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
