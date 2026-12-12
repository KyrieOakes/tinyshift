import Foundation
import Security

/// Only inspect the destination and copies known to Launch Services.
/// The installer never needs a path to the learning archive or preferences.
struct Preflight {
  static let identifier = "com.kyrieoakes.TinyShift"
  let version: String
  let build: Int

  enum Decision: Equatable {
    case install
    case update(String, Int)
    case current, newer, running, conflict
    case duplicate(URL)
  }

  func inspect(
    home: URL, otherCopies: [URL], running: Bool, receipt: Int? = nil
  ) -> Decision {
    if running { return .running }
    if let receipt, receipt > build { return .newer }
    let apps = home.appendingPathComponent("Applications", isDirectory: true)
    let app = apps.appendingPathComponent("TinyShift.app", isDirectory: true)
    let fm = FileManager.default
    for path in [apps, app] {
      var info = stat()
      if lstat(path.path, &info) == 0 {
        guard info.st_mode & S_IFMT == S_IFDIR, info.st_uid == geteuid() else {
          return .conflict
        }
      } else if errno != ENOENT {
        return .conflict
      }
    }
    let target = app.resolvingSymlinksInPath().standardizedFileURL
    for copy in otherCopies where fm.fileExists(atPath: copy.path) {
      if copy.resolvingSymlinksInPath().standardizedFileURL.path != target.path {
        return .duplicate(copy)
      }
    }
    if !fm.fileExists(atPath: app.path) { return .install }
    let infoURL = app.appendingPathComponent("Contents/Info.plist")
    let executable = app.appendingPathComponent("Contents/MacOS/TinyShift")
    let prefix = target.path + "/"
    guard infoURL.resolvingSymlinksInPath().path.hasPrefix(prefix),
      executable.resolvingSymlinksInPath().path.hasPrefix(prefix),
      fm.isExecutableFile(atPath: executable.path),
      let data = try? Data(contentsOf: infoURL),
      let info = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any],
      info["CFBundleIdentifier"] as? String == Self.identifier,
      info["CFBundleExecutable"] as? String == "TinyShift",
      info["CFBundlePackageType"] as? String == "APPL",
      let number = info["CFBundleVersion"] as? String,
      let installed = Int(number), installed > 0, String(installed) == number,
      let previous = info["CFBundleShortVersionString"] as? String,
      previous.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil,
      validSignature(app)
    else { return .conflict }
    if installed > build || previous.compare(version, options: .numeric) == .orderedDescending {
      return .newer
    }
    if installed == build { return version == previous ? .current : .conflict }
    return .update(previous, installed)
  }

  private func validSignature(_ url: URL) -> Bool {
    var code: SecStaticCode?
    let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures)
    guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else {
      return false
    }
    return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
  }
}
