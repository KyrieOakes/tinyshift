import AppKit
import Combine
import SwiftUI
import TinyShiftCore

@MainActor
final class Model: ObservableObject {
  enum Page { case home, stats }
  enum Board { case longBreak, opening }
  let clock: SessionClock
  let reminder: Reminder
  let audio: ShopAudio
  @Published var mix: SoundMix {
    didSet {
      if oldValue != mix {
        mix.save(in: defaults)
        audio.setMix(mix)
      }
    }
  }
  private let store: ArchiveStore?
  private let defaults: UserDefaults
  private var archive = Archive()
  private var diskReadable = true
  private var pulse: Timer?
  private var shouldResume = false
  private var pendingNotification: String?
  private var bell = OpeningBell()
  private var bellTimer: Timer?
  private var watchesForOpening = false
  @Published private var openingDay: Date?
  @Published private(set) var localDay: Date
  @Published private(set) var todayLoaves = 0
  @Published private var askingForBreak = false
  @Published var editing: Mode?
  @Published var settingsOpen = false
  @Published var openingReminders: Bool {
    didSet {
      defaults.set(openingReminders, forKey: "openingReminders")
      checkOpening()
    }
  }
  var board: Board? {
    guard session == nil, !preview, page == .home, editing == nil, !settingsOpen else { return nil }
    if askingForBreak { return .longBreak }
    return openingDay != nil ? .opening : nil
  }

  @Published var page: Page = .home
  @Published var market: Market { didSet { defaults.set(market.rawValue, forKey: "market") } }
  @Published var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: "focusMinutes") } }
  @Published var restMinutes: Int { didSet { defaults.set(restMinutes, forKey: "restMinutes") } }
  @Published var notify: Bool {
    didSet {
      defaults.set(notify, forKey: "notify")
      if !notify { reminder.clearOpening() }
    }
  }
  @Published var sound: Bool { didSet { defaults.set(sound, forKey: "sound") } }
  @Published var autoExpand: Bool { didSet { defaults.set(autoExpand, forKey: "autoExpand") } }
  @Published var calm: Bool { didSet { defaults.set(calm, forKey: "calm") } }
  @Published var pace: PlaybackRate { didSet { defaults.set(pace.rawValue, forKey: "pace") } }
  @Published var preview = false {
    didSet { if !preview && session == nil { audio.stop() } }
  }
  @Published private(set) var session: Session?
  @Published var completionBanner: UUID?
  @Published private(set) var shopPlan: MarketPlan?
  @Published private(set) var secondsLeft = 0
  @Published private(set) var extraSeconds = 0
  @Published private(set) var sold = 0
  @Published var confirmingStop = false
  @Published var storageIssue: String?
  @Published var didFinish = false
  var startWindow: (() -> Void)?
  var endWindow: (() -> Void)?
  var revealWindow: (() -> Void)?
  var closeWindow: (() -> Void)?

  var records: [ShiftRecord] { archive.records }
  var elapsed: Double { session?.elapsed(at: clock.now) ?? 0 }

  init(
    defaults: UserDefaults = .standard, store: ArchiveStore?, allowSystemAlerts: Bool,
    clock: SessionClock = SessionClock(), soundOutput: SoundOutput? = nil
  ) {
    self.clock = clock
    let initialMix = SoundMix(defaults: defaults)
    self.mix = initialMix
    self.audio = ShopAudio(output: soundOutput, mix: initialMix)
    self.localDay = Calendar.current.startOfDay(for: clock.now)
    self.defaults = defaults
    self.store = store
    self.reminder = Reminder(enabled: allowSystemAlerts)
    defaults.register(defaults: [
      "focusMinutes": 40, "restMinutes": 10, "autoExpand": true,
      "notify": true, "sound": true, "calm": false, "pace": PlaybackRate.normal.rawValue,
      "openingReminders": true,
    ])
    market = Market(rawValue: defaults.string(forKey: "market") ?? "") ?? .spring
    focusMinutes = min(120, max(1, defaults.integer(forKey: "focusMinutes")))
    restMinutes = min(120, max(1, defaults.integer(forKey: "restMinutes")))
    notify = defaults.bool(forKey: "notify")
    openingReminders = defaults.bool(forKey: "openingReminders")
    sound = defaults.bool(forKey: "sound")
    autoExpand = defaults.bool(forKey: "autoExpand")
    calm = defaults.bool(forKey: "calm")
    pace = PlaybackRate(stored: defaults.integer(forKey: "pace"))
    if let store {
      do { archive = try store.read() } catch {
        diskReadable = false
        storageIssue = "无法读取学习记录。原文件已保留，本次启动的记录只在内存中保存。"
      }
    }
    refreshDailyTotals(on: clock.now)
    reminder.tapped = { [weak self] id in self?.handleNotification(id) }
  }

  func restore() {
    guard var active = archive.active else { return }
    market = active.market
    active.advance(to: clock.now)
    show(active)
    if let key = pendingNotification { handleNotification(key) }
  }

  func minutes(_ mode: Mode) -> Int { mode == .focus ? focusMinutes : restMinutes }

  func start(_ mode: Mode) {
    guard session == nil, !preview, board == nil, editing == nil, !settingsOpen else { return }
    if mode == .rest && restMinutes >= focusMinutes {
      askingForBreak = true
      return
    }
    begin(mode)
  }

  func confirmBoard() {
    guard let board else { return }
    dismissBoard()
    begin(board == .longBreak ? .rest : .focus)
  }

  func adjustBreak() {
    guard board == .longBreak else { return }
    askingForBreak = false
    editing = .rest
  }

  func dismissBoard() {
    if askingForBreak {
      askingForBreak = false
    } else {
      openingDay = nil
      reminder.clearOpening()
    }
  }

  private func begin(_ mode: Mode) {
    guard session == nil && !preview else { return }
    let new = Session(
      mode: mode, market: market, minutes: minutes(mode), now: clock.now,
      seed: UInt64.random(in: UInt64.min...UInt64.max))
    didFinish = false
    show(new)
    if autoExpand { startWindow?() }
  }

  private func show(_ updated: Session) {
    pulse?.invalidate()
    pulse = nil
    session = updated
    shopPlan = updated.plan?.batch(at: updated.elapsed(at: clock.now))
    archive.store(updated)
    save()
    checkOpening()
    if updated.isRunning && !updated.reachedTarget {
      reminder.arm(updated, notify: notify, play: sound, clock: clock)
      audio.play(market: updated.market, plan: updated.plan, until: updated.duration) { [clock] in
        updated.elapsed(at: clock.now)
      }
    } else {
      audio.stop()
    }
    updateReadout(updated)
  }

  private func reachedTarget(_ active: Session) {
    show(active)
    if reminder.finish() { completionBanner = active.id }
  }

  func tick() {
    guard var active = session, active.isRunning else { return }
    if active.advance(to: clock.now) {
      reachedTarget(active)
    } else {
      updateReadout(active)
    }
  }

  private func updateReadout(_ active: Session) {
    let elapsed = active.elapsed(at: clock.now)
    let remaining = max(0, Int(ceil(active.duration - elapsed)))
    if remaining != secondsLeft { secondsLeft = remaining }
    let extra = max(0, Int(elapsed - active.duration))
    if extraSeconds != extra { extraSeconds = extra }
    if let current = shopPlan, elapsed >= current.refillAt, let plan = active.plan {
      let fresh = plan.batch(at: elapsed)
      shopPlan = fresh
      audio.restock(market: active.market, plan: fresh)
    }
    let amount = shopPlan?.cumulativeSales(at: elapsed) ?? 0
    if amount != sold { sold = amount }
    guard active.isRunning else { return }
    // Leave room for the chime. Resume the score at the real playhead, without
    // replaying the last sale or restarting it at every subsequent refill.
    if active.isOvertime, extra >= 3, !audio.isPlaying {
      audio.play(market: active.market, plan: shopPlan, until: .infinity) { [clock] in
        active.elapsed(at: clock.now)
      }
    }
    // Use the session clock on both sides of zero, including after missed callbacks.
    let delay = floor(elapsed) + 1 - elapsed
    let fire = Date().addingTimeInterval(max(0.004, delay))
    pulse?.invalidate()
    let timer = Timer(fire: fire, interval: 0, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    timer.tolerance = remaining == 1 || extra % 60 == 59 ? 0 : 0.025
    RunLoop.main.add(timer, forMode: .common)
    pulse = timer
  }

  func togglePause() {
    tick()
    guard var active = session, active.ended == nil, !confirmingStop else { return }
    if active.paused {
      active.resume(at: clock.now)
    } else {
      let reached = active.reachedTarget
      active.pause(at: clock.now)
      if !reached && active.reachedTarget {
        reachedTarget(active)
        return
      }
      reminder.cancel(id: active.id)
    }
    show(active)
  }

  func askToStop() {
    tick()
    guard let s = session, !s.reachedTarget, s.ended == nil, !confirmingStop else { return }
    shouldResume = s.isRunning
    if shouldResume { togglePause() }
    confirmingStop = session?.paused == true
  }

  func cancelStop() {
    confirmingStop = false
    if shouldResume && session?.paused == true { togglePause() }
    shouldResume = false
  }

  func endEarly() {
    confirmingStop = false
    guard var active = session, !active.reachedTarget else { return }
    active.endEarly(at: clock.now)
    if active.reachedTarget {
      reachedTarget(active)
    } else {
      returnHome(after: active)
    }
  }

  func confirmCompletion() {
    guard var active = session, active.reachedTarget else { return }
    if active.isOvertime { active.confirm(at: clock.now) }
    returnHome(after: active)
  }

  private func returnHome(after s: Session) {
    guard s.ended != nil else { return }
    pulse?.invalidate()
    pulse = nil
    audio.stop()
    didFinish = s.completed
    completionBanner = nil
    reminder.cancel(id: s.id)
    archive.store(s)
    archive.store(nil)
    save()
    page = .home
    session = nil
    shopPlan = nil
    checkOpening()
    endWindow?()
  }

  func handleNotification(_ key: String) {
    if key.hasPrefix(Reminder.openingPrefix) {
      refreshDailyTotals(on: clock.now)
      guard key == Reminder.openingKey(on: localDay), openingReminders, todayLoaves == 0,
        session?.mode != .focus, archive.active?.mode != .focus
      else { return }
      openingDay = localDay
      if session == nil {
        editing = nil
        preview = false
        settingsOpen = false
        page = .home
      }
      revealWindow?()
      return
    }
    guard let s = session else {
      if archive.active?.id.uuidString == key { pendingNotification = key }
      return
    }
    pendingNotification = nil
    guard s.id.uuidString == key else { return }
    tick()
    guard session?.reachedTarget == true else { return }
    revealWindow?()
  }

  func startOpeningChecks() {
    watchesForOpening = true
    checkOpening()
  }

  func stopOpeningChecks() {
    watchesForOpening = false
    bellTimer?.invalidate()
    bellTimer = nil
    reminder.clearOpening()
  }

  /// Use the same daily rounding for the home total, weekly bars and reminders.
  /// Day and time-zone notifications replace a repeating calendar poll in each view.
  private func refreshDailyTotals(on date: Date) {
    let today = Calendar.current.startOfDay(for: date)
    let total = Week(containing: date, records: records).days.first { $0.id == today }?.loaves ?? 0
    if localDay != today { localDay = today }
    if todayLoaves != total { todayLoaves = total }
  }

  /// Called at launch, at session boundaries, on wake, or by the single due timer.
  /// No run-loop polling, scene callbacks or service scheduled outside the process.
  func checkOpening() {
    let now = clock.now
    refreshDailyTotals(on: now)
    guard watchesForOpening else { return }
    let today = localDay
    let studying = session?.mode == .focus
    let sold = todayLoaves > 0
    let notifyNow = bell.evaluate(
      at: now, enabled: openingReminders, studying: studying, hasSales: sold)
    if !openingReminders || sold || studying || (openingDay != nil && openingDay != today) {
      if openingDay != nil { openingDay = nil }
      reminder.clearOpening()
    }
    if notifyNow {
      openingDay = today
      if notify && session?.reachedTarget != true { reminder.postOpening(on: today) }
    }
    bellTimer?.invalidate()
    bellTimer = nil
    guard let next = bell.next else { return }
    let fire = Date().addingTimeInterval(max(0.25, next.timeIntervalSince(now)))
    let timer = Timer(fire: fire, interval: 0, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.checkOpening() }
    }
    timer.tolerance = 6
    RunLoop.main.add(timer, forMode: .common)
    bellTimer = timer
  }

  func save() {
    guard diskReadable, let store else { return }
    do { try store.write(archive) } catch { storageIssue = "保存失败，记录暂时保留在本次运行中。请检查可用空间和文件权限。" }
  }
}
