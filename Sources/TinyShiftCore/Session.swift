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
  /// The reminder boundary and the accounting boundary can be different.
  /// Optional so receipts and unfinished sessions saved before this field still decode.
  public private(set) var targetReachedAt: Date?
  public private(set) var ended: Date?
  public private(set) var completed = false
  public var reachedTarget: Bool { targetReachedAt != nil || completed }
  public var isOvertime: Bool { mode == .focus && reachedTarget && ended == nil }
  public var paused: Bool { ended == nil && runningSince == nil }
  public var isRunning: Bool { runningSince != nil }
  /// A structurally decodable but inconsistent plan must never reach the renderer.
  var safeToRestore: Bool {
    let validDates = Date.distantPast...Date.distantFuture
    guard (60...7200).contains(duration), duration.truncatingRemainder(dividingBy: 60) == 0,
      [started, runningSince, targetReachedAt, ended].compactMap({ $0 }).allSatisfy(
        validDates.contains),
      segments.allSatisfy({
        $0.duration >= 0 && validDates.contains($0.start) && validDates.contains($0.end)
      })
    else { return false }
    if mode == .rest { return plan == nil }
    guard let plan, plan.duration == duration, plan.stock.count == Loaf.allCases.count,
      plan.stock.allSatisfy({ (0...120).contains($0) }), plan.total * 60 == Int(duration),
      (1...plan.total).contains(plan.orders.count)
    else { return false }
    var remaining = plan.stock
    var last = 0.0
    for order in plan.orders {
      guard (1...2).contains(order.items.count), order.delivery > last, order.delivery <= duration
      else { return false }
      for item in order.items { remaining[item.rawValue] -= 1 }
      last = order.delivery
    }
    return last == duration && remaining.allSatisfy { $0 == 0 }
  }

  public var credited: Double { segments.reduce(0) { $0 + $1.duration } }
  public var deadline: Date? {
    guard !reachedTarget else { return nil }
    return runningSince?.addingTimeInterval(max(duration - credited, 0))
  }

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
    let additional = runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0
    let total = credited + additional
    return mode == .rest ? min(duration, total) : total
  }

  /// One notification per target, even if the clock jumps or the user pauses later.
  /// Rest stops at the target. Focus keeps the same open segment until confirmation.
  @discardableResult public mutating func advance(to now: Date) -> Bool {
    guard let due = deadline, now >= due else { return false }
    targetReachedAt = due
    if mode == .rest {
      seal(at: due)
      ended = due
      completed = true
    }
    return true
  }

  /// Settle at the click itself, including fractions of a second since the last HUD tick.
  @discardableResult public mutating func confirm(at now: Date) -> Bool {
    guard isOvertime else { return false }
    seal(at: now)
    ended = max(now, segments.last?.end ?? started)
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
    guard ended == nil, !reachedTarget, !advance(to: now) else { return }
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
  public private(set) var completed: Bool
  /// A retained part of a cross-midnight shift has no outcome if its finish day was cleared.
  public private(set) var ended: Date?
  public private(set) var segments: [DateInterval]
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

  func removing(_ day: DateInterval) -> Self? {
    var result = self
    if let ended, ended >= day.start && ended < day.end {
      result.ended = nil
      result.completed = false
    }
    result.segments = segments.flatMap { segment -> [DateInterval] in
      guard segment.start < day.end, segment.end > day.start else { return [segment] }
      var kept = [DateInterval]()
      if segment.start < day.start {
        kept.append(DateInterval(start: segment.start, end: day.start))
      }
      if segment.end > day.end {
        kept.append(DateInterval(start: day.end, end: segment.end))
      }
      return kept
    }
    return result.segments.isEmpty && result.ended == nil ? nil : result
  }
}
