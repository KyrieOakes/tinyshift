import Foundation

/// The in-progress round and history share one atomic save, so a restart won't double-credit a shift.
public struct Archive: Codable, Equatable, Sendable {
  public private(set) var active: Session?
  public private(set) var records = [ShiftRecord]()
  public init() {}

  public mutating func store(_ session: Session?) {
    active = session
    if let session, let record = ShiftRecord(session),
      !records.contains(where: { $0.id == record.id })
    {
      records.append(record)
    }
  }
}

public struct ArchiveStore: Sendable {
  public let url: URL
  public init(url: URL) { self.url = url }

  public func read() throws -> Archive {
    guard FileManager.default.fileExists(atPath: url.path) else { return Archive() }
    return try JSONDecoder().decode(Archive.self, from: Data(contentsOf: url))
  }

  public func write(_ archive: Archive) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true)
    try JSONEncoder().encode(archive).write(to: url, options: .atomic)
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
    for record in records where record.ended >= start {
      for i in days.indices {
        let day = days[i].interval
        for segment in record.segments {
          days[i].seconds += day.intersection(with: segment)?.duration ?? 0
        }
        if record.ended >= day.start && record.ended < day.end {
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
