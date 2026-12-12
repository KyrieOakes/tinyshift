import Foundation

/// Effective time includes Mac sleep. Wall time determines the local day to credit.
/// Hold a single instance for the process so clock adjustments cannot skip an order.
public struct SessionClock: Sendable {
  private let read: @Sendable () -> Date
  public init() {
    let origin = ContinuousClock.now
    let epoch = Date()
    self.read = {
      let interval = origin.duration(to: .now).components
      return epoch.addingTimeInterval(
        Double(interval.seconds) + Double(interval.attoseconds) / 1e18
      )
    }
  }

  /// Isolated tests and visual proofs can advance the same timeline without changing macOS time.
  public init(reading: @escaping @Sendable () -> Date) { self.read = reading }
  public var now: Date { read() }
}

public struct Session: Equatable, Codable, Identifiable, Sendable {
  public let id: UUID
  public let mode: Mode
  public let market: Market
  public let duration: Double
  public let plan: MarketPlan?
  public let started: Date
  public private(set) var segments: [DateInterval] = []
  private var runningSince: Date?
  public private(set) var ended: Date?
  public private(set) var completed = false
  public var paused: Bool { ended == nil && runningSince == nil }
  public var isRunning: Bool { runningSince != nil }
  public var credited: Double { segments.reduce(0) { $0 + $1.duration } }
  public var deadline: Date? { runningSince?.addingTimeInterval(max(duration - credited, 0)) }

  public init(mode: Mode, market: Market, minutes: Int, now: Date, seed: UInt64) {
    self.id = UUID()
    self.mode = mode
    self.market = market
    self.started = now
    self.runningSince = now
    let minutes = max(1, min(120, minutes))
    self.duration = Double(minutes * 60)
    self.plan = mode == .focus ? MarketPlan(minutes: minutes, seed: seed) : nil
  }

  public func elapsed(at now: Date) -> Double {
    if completed { return duration }
    if let deadline, now >= deadline { return duration }
    let additional = runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0
    return min(duration, credited + additional)
  }

  /// True only at the first transition to completed. Handles late ticks after sleep.
  @discardableResult public mutating func advance(to now: Date) -> Bool {
    guard let due = deadline, now >= due else { return false }
    seal(at: due)
    ended = due
    completed = true
    return true
  }

  public mutating func pause(at now: Date) {
    guard isRunning, !advance(to: now) else { return }
    seal(at: now)
  }

  public mutating func resume(at now: Date) {
    guard paused else { return }
    runningSince = max(now, segments.last?.end ?? started)
  }

  public mutating func endEarly(at now: Date) {
    guard ended == nil, !advance(to: now) else { return }
    seal(at: now)
    ended = max(now, segments.last?.end ?? started)
  }

  private mutating func seal(at now: Date) {
    if let began = runningSince, now > began {
      segments.append(DateInterval(start: began, end: now))
    }
    runningSince = nil
  }

  public static func countdown(_ remaining: Double) -> String {
    let seconds = max(0, Int(ceil(remaining)))
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
  }
}

public struct ShiftRecord: Equatable, Identifiable, Codable, Sendable {
  public let id: UUID
  public let market: Market
  public let planned: Double
  public let completed: Bool
  public let ended: Date
  public let segments: [DateInterval]
  public var duration: Double { segments.reduce(0) { $0 + $1.duration } }

  public init?(_ session: Session) {
    guard session.mode == .focus, let ended = session.ended, session.credited > 0 else {
      return nil
    }
    self.id = session.id
    self.market = session.market
    self.planned = session.duration
    self.completed = session.completed
    self.ended = ended
    self.segments = session.segments
  }
}
