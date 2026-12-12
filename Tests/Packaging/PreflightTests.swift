import Foundation

/// Exercise the real decision logic with signed copies in a throwaway home.
/// FileManager models a whole-bundle update. No app or installer is launched.
@main
struct PreflightTests {
  struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
  }

  static func main() {
    do {
      guard CommandLine.arguments.count == 2 else { throw Failure("Expected a release .app") }
      try run(candidate: URL(fileURLWithPath: CommandLine.arguments[1]))
    } catch {
      fputs("Preflight tests failed: \(error)\n", stderr)
      exit(1)
    }
  }

  static func run(candidate: URL) throws {
    let fm = FileManager.default
    let infoPath = "Contents/Info.plist"
    let original = try Data(contentsOf: candidate.appendingPathComponent(infoPath))
    guard
      let info = try PropertyListSerialization.propertyList(from: original, format: nil)
        as? [String: Any], info["CFBundleIdentifier"] as? String == Preflight.identifier,
      let version = info["CFBundleShortVersionString"] as? String,
      let value = info["CFBundleVersion"] as? String, let build = Int(value), build >= 2
    else { throw Failure("Invalid candidate or no preceding positive build number") }

    let home = fm.temporaryDirectory.appendingPathComponent("TinyShift Test \(UUID())")
    try fm.createDirectory(
      at: home, withIntermediateDirectories: false,
      attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: home) }
    let apps = home.appendingPathComponent("Applications")
    let app = apps.appendingPathComponent("TinyShift.app")
    let staged = home.appendingPathComponent("Incoming.app")
    let oldResource = app.appendingPathComponent("Contents/Resources/Obsolete.txt")
    let a = Preflight(version: version, build: build - 1)
    let b = Preflight(version: version, build: build)
    var count = 0
    func expect(
      _ check: Preflight, _ expected: Preflight.Decision, copies: [URL] = [],
      running: Bool = false, receipt: Int? = nil, line: Int = #line
    ) throws {
      let actual = check.inspect(
        home: home, otherCopies: copies, running: running, receipt: receipt)
      guard actual == expected else {
        throw Failure("Line \(line): expected \(expected), got \(actual)")
      }
      count += 1
    }

    // Sign each variant so a bad signature cannot mask a version or identifier bug.
    func signFixture(_ release: Preflight, identifier: String = Preflight.identifier) throws {
      var fields = info
      fields["CFBundleVersion"] = String(release.build)
      fields["CFBundleShortVersionString"] = release.version
      fields["CFBundleIdentifier"] = identifier
      let encoded = try PropertyListSerialization.data(
        fromPropertyList: fields, format: .xml, options: 0)
      try encoded.write(to: app.appendingPathComponent(infoPath), options: .atomic)
      let sign = Process()
      sign.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
      sign.arguments = ["--force", "--sign", "-", "--timestamp=none", app.path]
      sign.standardError = FileHandle.nullDevice
      try sign.run()
      sign.waitUntilExit()
      guard sign.terminationStatus == 0 else { throw Failure("Could not sign the test copy") }
    }

    try expect(a, .install)
    try expect(b, .install, copies: [staged], receipt: build)
    try expect(a, .newer, receipt: build)
    try fm.createDirectory(at: apps, withIntermediateDirectories: false)
    try fm.copyItem(at: candidate, to: app)
    try Data("removed in B".utf8).write(to: oldResource)
    try signFixture(a)
    let history = home.appendingPathComponent("Library/Application Support/TinyShift/history.json")
    let prefs = home.appendingPathComponent("Library/Preferences/\(Preflight.identifier).plist")
    let settings: [String: Any] = ["focusMinutes": 35, "market": "evening", "shop.effects": false]
    let snapshots = [
      history: Data(#"{"schemaVersion":1,"records":[]}"#.utf8),
      prefs: try PropertyListSerialization.data(
        fromPropertyList: settings, format: .binary, options: 0),
    ]
    for (file, bytes) in snapshots {
      try fm.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try bytes.write(to: file)
    }
    try expect(a, .current)
    try expect(b, .running, running: true)
    try expect(b, .update(version, a.build), copies: [app], receipt: a.build)
    try fm.copyItem(at: candidate, to: staged)
    try expect(b, .duplicate(staged), copies: [app, staged])
    _ = try fm.replaceItemAt(app, withItemAt: staged, options: .usingNewMetadataOnly)
    guard !fm.fileExists(atPath: oldResource.path),
      try Data(contentsOf: app.appendingPathComponent(infoPath)) == original
    else { throw Failure("The entire old bundle was not replaced") }
    try expect(b, .current, copies: [app], receipt: build)
    try expect(a, .newer)
    try fm.moveItem(at: app, to: staged)
    try expect(b, .duplicate(staged), copies: [staged], receipt: build)
    try fm.createSymbolicLink(at: app, withDestinationURL: staged)
    try expect(b, .conflict)
    try fm.removeItem(at: app)
    try Data("unrelated".utf8).write(to: app)
    try expect(b, .conflict)
    try fm.removeItem(at: app)
    try fm.moveItem(at: staged, to: app)

    let nine = Preflight(version: "0.9.0", build: 9)
    let ten = Preflight(version: "0.10.0", build: 10)
    try signFixture(nine)
    try expect(ten, .update(nine.version, nine.build))
    try signFixture(ten)
    try expect(Preflight(version: nine.version, build: 11), .newer)
    try expect(Preflight(version: "0.11.0", build: 10), .conflict)
    try signFixture(a, identifier: "org.example.Unrelated")
    try expect(b, .conflict)
    try signFixture(a)
    try Data("changed".utf8).write(
      to: app.appendingPathComponent("Contents/Resources/Completion.wav"))
    try expect(b, .conflict)
    try fm.removeItem(at: apps)
    try fm.createSymbolicLink(at: apps, withDestinationURL: home)
    try expect(b, .conflict)
    for (file, bytes) in snapshots {
      guard try Data(contentsOf: file) == bytes else { throw Failure("User files changed") }
    }
    print(
      "Preflight: \(count) decisions passed. Simulated A → B removed obsolete resources and preserved isolated data."
    )
  }
}
