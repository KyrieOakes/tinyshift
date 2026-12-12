import Foundation
import TinyShiftCore

/// Rehearse a single purchase or play a full minute, including its street traffic.
/// The shop can be scrubbed both ways without opening a session or writing a record.
public struct TrialClip: Identifiable {
  public let market: Market
  public let plan: MarketPlan
  let visit: Visit
  public enum Section: String { case first, last, minute }
  public let section: Section
  public var id: String { "\(market.rawValue)-\(section.rawValue)-\(visit.order.guest.rawValue)" }
  public var start: Double { section == .minute ? 0 : visit.entry }
  public var delivery: Double { visit.order.delivery - start }
  public var length: Double { visit.gone - start + 0.30 }
  public var guest: Guest { visit.order.guest }
  public var pick: Double { visit.order.pickStart(0) - start }

  private static let samples: [MarketPlan] = {
    var openings = [MarketPlan?](repeating: nil, count: Guest.allCases.count)
    var closings = openings
    for seed in 0..<1024 {
      let p = MarketPlan(minutes: 40, seed: UInt64(seed))
      let first = p.orders[0]
      let final = p.orders[p.orders.count - 1]
      if first.items == [.croissant] { openings[first.guest.rawValue] = p }
      closings[final.guest.rawValue] = p
      if !openings.contains(nil), !closings.contains(nil) { break }
    }
    return (openings + closings).map { $0 ?? MarketPlan(minutes: 40, seed: 71) }
  }()

  // Each preview uses a genuine one-minute order, with the same stable street
  // layout as its offline review film. Look up by identity, even across SDKs.
  private static let minutes: [Guest: MarketPlan] = {
    var samples = [Guest: MarketPlan]()
    for seed in [1, 71, 11, 47] + Array(0..<1024) {
      let plan = MarketPlan(minutes: 1, seed: UInt64(seed))
      let guest = plan.orders[0].guest
      if samples[guest] == nil { samples[guest] = plan }
      if samples.count == Guest.allCases.count { break }
    }
    return samples
  }()

  public init(market: Market, section: Section, guest: Guest) {
    self.market = market
    self.section = section
    let plan: MarketPlan
    switch section {
    case .first: plan = Self.samples[guest.rawValue]
    case .last: plan = Self.samples[Guest.allCases.count + guest.rawValue]
    case .minute: plan = Self.minutes[guest] ?? MarketPlan(minutes: 1, seed: 71)
    }
    self.plan = plan
    self.visit = Visit(
      plan: plan, index: section == .last ? plan.orders.count - 1 : 0, market: market)
  }

  public func phase(_ offset: Double) -> String {
    let t = start + offset
    let order = visit.order
    if t < visit.entry { return "街坊散步" }
    if t < visit.atLine { return "走进街市" }
    if t < visit.stepUp { return "挑选面包" }
    if t < visit.atCounter { return "走到柜台" }
    if t < order.pickStart(0) { return "小柏招呼客人" }
    if t < order.place(0) { return "番茄夹牛角包" }
    if t < order.delivery - 4.2 { return "放入托盘" }
    if t < order.delivery - 2.05 { return "小柏装袋" }
    if t < order.offer { return "收下硬币" }
    if t < order.delivery { return "递出纸袋" }
    if t < visit.gone { return "带着面包离开" }
    return section == .first ? "第一单完成" : "今日售罄"
  }
}
