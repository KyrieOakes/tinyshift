import Foundation

/// A sparse, one-shot schedule. Only the open app can ring it. Missed intervals
/// while asleep collapse into one reminder and never replay as a burst.
public struct OpeningBell: Equatable, Sendable {
  public static let interval: TimeInterval = 20 * 60
  public private(set) var next: Date?
  public init() {}

  @discardableResult public mutating func evaluate(
    at now: Date, enabled: Bool, studying: Bool, hasSales: Bool, calendar: Calendar = .current
  ) -> Bool {
    guard enabled, !studying else {
      next = nil
      return false
    }
    if hasSales {
      let tomorrow = calendar.dateInterval(of: .day, for: now)!.end
      next = tomorrow.addingTimeInterval(Self.interval)
      return false
    }
    let ordinary = now.addingTimeInterval(Self.interval)
    guard let deadline = next else {
      next = ordinary
      return false
    }
    guard deadline <= now else {
      next = min(deadline, ordinary)
      return false
    }
    next = ordinary
    return true
  }
}
