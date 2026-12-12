import Darwin
import Foundation

/// The in-progress round and history share one atomic save, so a restart won't double-credit a shift.
public struct Archive: Codable, Equatable, Sendable {
  private let schemaVersion: Int
  public private(set) var active: Session?
  public private(set) var records = [ShiftRecord]()
  public init() { schemaVersion = 1 }

  public init(from decoder: Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    // Unversioned development saves have the same fields as schema 1.
    schemaVersion =
      fields.contains(.schemaVersion)
      ? try fields.decode(Int.self, forKey: .schemaVersion) : 1
    guard schemaVersion == 1 else { throw CocoaError(.fileReadUnsupportedScheme) }
    active = try fields.decodeIfPresent(Session.self, forKey: .active)
    records = try fields.decode([ShiftRecord].self, forKey: .records)
    guard active?.safeToRestore != false, Set(records.map(\.id)).count == records.count else {
      throw CocoaError(.fileReadCorruptFile)
    }
  }

  public mutating func store(_ session: Session?) {
    active = session
    if let session, let record = ShiftRecord(session),
      !records.contains(where: { $0.id == record.id })
    {
      records.append(record)
    }
  }

  /// Day boundaries come from the user's calendar, including 23- and 25-hour days.
  public func clearing(_ day: DateInterval) -> Archive {
    var result = self
    result.records = records.compactMap { $0.removing(day) }
    return result
  }
}

public struct ArchiveStore: Sendable {
  public let url: URL
  public init(url: URL) { self.url = url }

  // Resolve the private application folder once. Do not follow links or change
  // permissions on Application Support, the home directory or a shared parent.
  private func openDirectory(create: Bool) throws -> Int32? {
    let folder = url.deletingLastPathComponent()
    if create {
      try FileManager.default.createDirectory(
        at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
      if mkdir(folder.path, 0o700) != 0 && errno != EEXIST {
        throw CocoaError(.fileWriteNoPermission)
      }
    }
    let fd = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    if fd < 0 && !create && errno == ENOENT { return nil }
    var info = stat()
    guard fd >= 0, fstat(fd, &info) == 0, info.st_uid == geteuid(),
      info.st_mode & 0o077 == 0
        || (folder.lastPathComponent == "TinyShift" && fchmod(fd, info.st_mode & 0o700) == 0)
    else {
      if fd >= 0 { close(fd) }
      throw CocoaError(.fileReadNoPermission)
    }
    return fd
  }

  public func read() throws -> Archive {
    guard let directory = try openDirectory(create: false) else { return Archive() }
    defer { close(directory) }
    return try read(in: directory)
  }

  private func read(in directory: Int32) throws -> Archive {
    let fd = openat(
      directory, url.lastPathComponent, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    if fd < 0 && errno == ENOENT { return Archive() }
    guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
    let source = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? source.close() }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_nlink == 1,
      info.st_mode & S_IFMT == S_IFREG,
      info.st_mode & 0o077 == 0 || fchmod(fd, info.st_mode & 0o600) == 0
    else { throw CocoaError(.fileReadNoPermission) }
    return try JSONDecoder().decode(Archive.self, from: source.readToEnd() ?? Data())
  }

  private func replace(with data: Data, in directory: Int32) throws {
    let name = ".save-" + UUID().uuidString
    let fd = openat(directory, name, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
    guard fd >= 0 else { throw CocoaError(.fileWriteNoPermission) }
    defer { unlinkat(directory, name, 0) }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try file.write(contentsOf: data)
    try file.synchronize()
    try file.close()
    guard renameat(directory, name, directory, url.lastPathComponent) == 0 else {
      throw CocoaError(.fileWriteUnknown)
    }
  }

  /// Cooperating app instances must not restore a cleared history on their next save.
  public func write(_ archive: Archive, replacing expected: Archive? = nil) throws {
    guard let directory = try openDirectory(create: true) else {
      throw CocoaError(.fileWriteUnknown)
    }
    defer { close(directory) }
    let data = try JSONEncoder().encode(archive)
    var coordinationError: NSError?
    var result: Result<Void, Error>?
    NSFileCoordinator().coordinate(
      writingItemAt: url, options: .forReplacing, error: &coordinationError
    ) { _ in
      result = Result {
        let current = try read(in: directory)
        if let expected, current != expected {
          throw CocoaError(.fileWriteFileExists)
        }
        try replace(with: data, in: directory)
      }
    }
    if let coordinationError { throw coordinationError }
    guard let result else { throw CocoaError(.fileWriteUnknown) }
    try result.get()
  }
}

public struct Week: Sendable {
  public struct Day: Sendable, Identifiable {
    public let interval: DateInterval
    public var id: Date { interval.start }
    public fileprivate(set) var seconds: Double = 0
    /// Add segments before converting, so two half-minute sessions make one loaf.
    /// Allow for floating-point noise when summing dates around a pause boundary.
    public var loaves: Int { Int((seconds + 0.000001) / 60) }
    public fileprivate(set) var completions = 0
    public fileprivate(set) var partials = 0
  }

  public let days: [Day]
  public let start: Date
  public let end: Date
  public let meanCompleted: Double?
  public var loaves: Int { days.reduce(0) { $0 + $1.loaves } }
  public var averageLoaves: Double? { meanCompleted.map { $0 / 60 } }
  public var focusedDays: Int { days.filter { $0.seconds > 0 }.count }
  public var seconds: Double { days.reduce(0) { $0 + $1.seconds } }
  public var completions: Int { days.reduce(0) { $0 + $1.completions } }

  public init(containing date: Date, records: [ShiftRecord], calendar: Calendar = .current) {
    var cal = calendar
    cal.firstWeekday = 2
    let start = cal.dateInterval(of: .weekOfYear, for: date)!.start
    var days = (0..<7).map { i -> Day in
      let day = cal.date(byAdding: .day, value: i, to: start)!
      return Day(interval: cal.dateInterval(of: .day, for: day)!)
    }
    let end = days[6].interval.end
    var sum: Double = 0
    var count = 0
    for record in records where (record.ended ?? record.segments.last?.end ?? .distantPast) >= start
    {
      for i in days.indices {
        let day = days[i].interval
        for segment in record.segments {
          days[i].seconds += day.intersection(with: segment)?.duration ?? 0
        }
        if let ended = record.ended, ended >= day.start && ended < day.end {
          if record.completed {
            sum += record.duration
            count += 1
            days[i].completions += 1
          } else {
            days[i].partials += 1
          }
        }
      }
    }
    self.start = start
    self.end = end
    self.days = days
    self.meanCompleted = count > 0 ? sum / Double(count) : nil
  }
}
