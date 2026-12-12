import AppKit
import SwiftUI
import TinyShiftCore

@MainActor
@main
struct TinyShiftMain {
  static func main() {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.setActivationPolicy(.regular)
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private var window: NSWindow!
  private let model: Model
  private var automaticFullScreen = false
  private var enteringFullScreen = false
  private var leaveAfterEntering = false

  override init() {
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[
      0]
    let archive = ArchiveStore(url: support.appendingPathComponent("TinyShift/history.json"))
    #if DEBUG
      if CommandLine.arguments.contains("--demo")
        || Bundle.main.bundleIdentifier == "com.kyrieoakes.TinyShift.preview"
      {
        let defaults = UserDefaults(suiteName: "TinyShift.Demo.\(UUID())")!
        model = Model(
          defaults: defaults, store: nil, allowSystemAlerts: false, soundOutput: DeviceAudio(),
          startsFullScreen: false)
      } else {
        model = Model(store: archive, allowSystemAlerts: true, soundOutput: DeviceAudio())
      }
    #else
      model = Model(store: archive, allowSystemAlerts: true, soundOutput: DeviceAudio())
    #endif
    super.init()
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    installMenus()
    let hosting = NSHostingView(
      rootView: RootView { [weak self] in self?.toggleFullScreen() }
        .environmentObject(model))
    hosting.sizingOptions = []
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
      styleMask: [.titled, .resizable, .closable, .miniaturizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.delegate = self
    window.title = "TinyShift"
    window.isReleasedWhenClosed = false
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.titlebarSeparatorStyle = .none
    window.collectionBehavior = [.fullScreenPrimary]
    window.contentView = hosting
    window.contentMinSize = NSSize(width: 810, height: 600)
    window.center()
    window.setFrameAutosaveName("TinyShift.Main")
    model.startWindow = { [weak self] in self?.expand() }
    model.endWindow = { [weak self] in self?.collapse() }
    model.revealWindow = { [weak self] in self?.reveal() }
    model.closeWindow = { [weak self] in self?.window.performClose(nil) }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(woke),
      name: NSWorkspace.didWakeNotification, object: nil)
    model.restore()
    model.startOpeningChecks()
    NotificationCenter.default.addObserver(
      self, selector: #selector(woke), name: .NSCalendarDayChanged, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(woke), name: .NSSystemTimeZoneDidChange, object: nil)
    reveal()
  }

  @objc private func woke(_ notification: Notification) {
    model.tick()
    if notification.name == NSWorkspace.didWakeNotification { model.audio.synchronize() }
    model.checkOpening()
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    // Recover a coalesced deadline or calendar notification after App Nap.
    model.tick()
    model.checkOpening()
  }

  private func reveal() {
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if window != nil { reveal() }
    return true
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    while !model.save(reportIssue: false) {
      reveal()
      let alert = NSAlert()
      alert.messageText = "还有记录没有保存"
      alert.informativeText = "原记录已保留。请检查可用空间、文件权限和其他正在运行的副本。取消退出可以保留本次进度。"
      alert.addButton(withTitle: "取消退出")
      alert.addButton(withTitle: "重试保存")
      alert.addButton(withTitle: "放弃未保存的进度并退出").hasDestructiveAction = true
      switch alert.runModal() {
      case .alertSecondButtonReturn: continue
      case .alertThirdButtonReturn: return .terminateNow
      default: return .terminateCancel
      }
    }
    return .terminateNow
  }

  func applicationWillTerminate(_ notification: Notification) {
    model.audio.stop()
    model.stopOpeningChecks()
    NotificationCenter.default.removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }

  private func expand() {
    guard !window.styleMask.contains(.fullScreen), !enteringFullScreen else { return }
    automaticFullScreen = true
    window.toggleFullScreen(nil)
  }
  private func collapse() {
    guard automaticFullScreen else { return }
    if enteringFullScreen {
      leaveAfterEntering = true
      return
    }
    automaticFullScreen = false
    if window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
  }
  private func toggleFullScreen() {
    guard !enteringFullScreen else { return }
    automaticFullScreen = !window.styleMask.contains(.fullScreen)
    window.toggleFullScreen(nil)
  }

  func windowWillEnterFullScreen(_ notification: Notification) { enteringFullScreen = true }
  func windowDidEnterFullScreen(_ notification: Notification) {
    enteringFullScreen = false
    if leaveAfterEntering {
      leaveAfterEntering = false
      collapse()
    }
  }
  func windowDidFailToEnterFullScreen(_ window: NSWindow) {
    enteringFullScreen = false
    leaveAfterEntering = false
    automaticFullScreen = false
  }
  func windowWillExitFullScreen(_ notification: Notification) { automaticFullScreen = false }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    model.closeDeveloperMode()
    if model.session != nil {
      sender.orderOut(nil)
      return false
    }
    return true
  }

  private func installMenus() {
    let bar = NSMenu()
    func menu(_ name: String) -> NSMenu {
      let menu = NSMenu(title: name)
      bar.addItem(withTitle: name, action: nil, keyEquivalent: "").submenu = menu
      return menu
    }
    let app = menu("TinyShift")
    app.addItem(
      withTitle: "关于 TinyShift", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
      keyEquivalent: "")
    app.addItem(.separator())
    app.addItem(
      withTitle: "隐藏 TinyShift", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    app.addItem(
      withTitle: "退出 TinyShift", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let edit = menu("编辑")
    edit.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
    edit.addItem(.separator())
    edit.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    edit.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    edit.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    let windows = menu("窗口")
    windows.addItem(
      withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    windows.addItem(
      withTitle: "切换全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"
    )
    .keyEquivalentModifierMask = [.control, .command]
    windows.addItem(
      withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    NSApp.mainMenu = bar
    NSApp.windowsMenu = windows
  }
}

struct RootView: View {
  @EnvironmentObject private var model: Model
  @Environment(\.accessibilityReduceMotion) private var reduced
  let fullScreen: () -> Void
  var body: some View {
    let modal = model.board != nil || model.developerPanel != nil
    ZStack {
      model.market.paper.ignoresSafeArea()
      if let session = model.session {
        RunningView(session: session, fullScreen: fullScreen)
          .transition(
            .scale(scale: 0.47, anchor: UnitPoint(x: session.mode == .focus ? 0.25 : 0.75, y: 0.53))
              .combined(with: .opacity))
      } else if model.preview {
        TrialView().transition(.opacity)
      } else {
        Home().transition(.opacity)
          .blur(radius: modal ? 4 : 0)
          .disabled(modal)
          .accessibilityHidden(modal)
        if modal {
          ZStack(alignment: .top) {
            if let panel = model.developerPanel {
              DeveloperNotice(panel: panel)
              if panel == .tools { DeveloperExitButton().padding(.top, 22) }
            } else if let board = model.board {
              BakeryNotice(board: board)
            }
          }
          .accessibilityElement(children: .contain)
          .accessibilityAddTraits(.isModal)
          .transition(.opacity)
          .zIndex(4)
        }
      }
    }
    .overlay(alignment: .top) {
      if model.developerMode && (model.preview || model.session != nil) {
        DeveloperExitButton().padding(.top, 22)
      }
    }
    .animation(reduced ? nil : .easeInOut(duration: 0.4), value: model.session?.id)
    .animation(reduced ? nil : .easeInOut(duration: 0.25), value: model.preview)
    .animation(reduced ? nil : .easeOut(duration: 0.18), value: model.board)
    .animation(reduced ? nil : .easeOut(duration: 0.18), value: model.developerPanel)
    .alert(
      "本地记录",
      isPresented: Binding(
        get: { model.storageIssue != nil }, set: { if !$0 { model.storageIssue = nil } })
    ) {
      Button("知道了", role: .cancel) { model.storageIssue = nil }
    } message: {
      Text(model.storageIssue ?? "")
    }
  }
}
