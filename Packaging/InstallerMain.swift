import AppKit

@main
struct InstallerMain {
  static func main() {
    let args = CommandLine.arguments
    guard getuid() == geteuid(), geteuid() != 0, args.count == 3,
      let build = Int(args[2]), build > 0
    else { stop("请选择仅为当前用户安装。") }
    let home = FileManager.default.homeDirectoryForCurrentUser
    guard home.path != "/", home.isFileURL else { stop("无法确认当前账户的个人目录。") }
    let check = Preflight(version: args[1], build: build)
    let running = !NSRunningApplication.runningApplications(
      withBundleIdentifier: Preflight.identifier
    ).isEmpty
    var copies = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: Preflight.identifier)
    copies.append(URL(fileURLWithPath: "/Applications/TinyShift.app"))
    switch check.inspect(home: home, otherCopies: copies, running: running, receipt: receipt(home))
    {
    case .install: return
    case .update(let old, let number):
      // The native Installer has already obtained confirmation and enforces must-close.
      print("更新 TinyShift \(old) (\(number)) → \(check.version) (\(build))。保留记录和偏好。")
    case .running: stop("请先暂停或完成本轮，按 ⌘ Q 正常退出 TinyShift，再重新打开安装包。")
    case .current: stop("已经安装这个版本，可以直接打开 TinyShift。")
    case .newer: stop("这台 Mac 上已有更新版本，请打开已安装的 TinyShift。")
    case .conflict: stop("无法确认「应用程序」文件夹或同名应用的身份。请先检查原应用，安装已停止。")
    case .duplicate(let copy):
      stop("发现另一份应用，请先核对它的位置，保留一份后再试。", location: copy.path)
    }
  }

  // Some macOS versions do not expose user receipts to pkgutil. A stale
  // same-build receipt never blocks reinstalling an app that was removed.
  static func receipt(_ home: URL) -> Int? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/sbin/pkgutil")
    process.arguments = ["--volume", home.path, "--pkg-info-plist", Preflight.identifier + ".pkg"]
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    do { try process.run() } catch { return nil }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0,
      let fields = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any],
      let version = fields["pkg-version"] as? String
    else { return nil }
    return Int(version)
  }

  static func stop(_ message: String, location: String? = nil) -> Never {
    // Do not put account names or paths in the install log.
    fputs("TinyShift: " + message + "\n", stderr)
    if ProcessInfo.processInfo.environment["COMMAND_LINE_INSTALL"] == nil {
      let detail = message + (location.map { "\n" + $0 } ?? "")
      CFUserNotificationDisplayNotice(
        60, CFOptionFlags(kCFUserNotificationNoteAlertLevel), nil, nil, nil,
        "TinyShift · 已停止安装" as CFString, detail as CFString, "知道了" as CFString)
    }
    exit(1)
  }
}
