import Foundation

public enum Market: String, CaseIterable, Identifiable, Codable, Sendable {
  case spring, evening
  public static let shopName = "番茄-小柏 幸福面包房"
  public var id: Self { self }
  public var name: String { self == .spring ? "春日小镇" : "黄昏街市" }
}

public enum Mode: String, CaseIterable, Identifiable, Codable, Sendable {
  case focus, rest
  public var id: Self { self }
  public var name: String { self == .focus ? "学习" : "休息" }
  public var defaultMinutes: Int { self == .focus ? 40 : 10 }
  public var finishedName: String { self == .focus ? "目标达成" : "休息结束" }
}

public enum Loaf: Int, CaseIterable, Sendable, Codable {
  case pretzel, croissant, baguette
}

public enum Guest: Int, CaseIterable, Sendable, Codable {
  case bear, duck, raccoon, hedgehog
}

/// Relative times are in effective seconds since opening the shop.
/// Only the order schedule determines inventory. No sprite callback changes it.
public struct Order: Equatable, Sendable, Codable {
  public let guest: Guest
  public let items: [Loaf]
  public let delivery: Double

  public var start: Double { delivery - 10 - 2.5 * Double(items.count - 1) }
  public func pickStart(_ index: Int) -> Double { start + 2 + Double(index) * 2.5 }
  public func grip(_ index: Int) -> Double { pickStart(index) + 0.95 }
  public func place(_ index: Int) -> Double { pickStart(index) + 2.00 }
  public var ready: Double { delivery - 5.00 }
  public var pack: Double { delivery - 3.05 }
  public var paid: Double { delivery - 1.45 }
  public var offer: Double { delivery - 0.95 }
}

public enum Service: Equatable, Sendable {
  case idle, hello
  case picking(Int)
  case ready, bagging, payment, offering, closed
}

public struct Inventory: Equatable, Sendable {
  public var baskets: [Int]
  public var tongs: Loaf?
  public var tray = [Loaf]()
  public var bag = [Loaf]()
  public var sold = 0

  public var inShop: Int { baskets.reduce(0, +) + (tongs == nil ? 0 : 1) + tray.count + bag.count }
  public var total: Int { sold + inShop }
}

public struct ShopFrame: Equatable, Sendable {
  public let inventory: Inventory
  public let service: Service
  public let next: Int
  public let time: Double
}

public struct MarketPlan: Equatable, Sendable, Codable {
  public let duration: Double
  public let stock: [Int]
  public let orders: [Order]
  /// Sessions saved before the street was animated have no seed. Their orders still replay.
  package let seed: UInt64?
  public var total: Int { stock.reduce(0, +) }

  /// Orders, the street and sound cues all use the original session clock.
  /// Keep the previous batch visible through the customer's full exit.
  package static let farewell: Double = 8
  private static let refillMinutes = 6
  package var batchStart: Double { duration - Double(total * 60) }
  package var refillAt: Double { duration + Self.farewell }

  /// Seek straight to one small batch. Neither the save nor the work done on a
  /// wake grows with the number of extra minutes. Only call on the original plan.
  package func batch(at elapsed: Double) -> MarketPlan {
    guard elapsed >= refillAt else { return self }
    let length = Double(Self.refillMinutes * 60)
    let index = Int((elapsed - refillAt) / length)
    return MarketPlan(refilling: self, index: index)
  }

  private init(refilling original: MarketPlan, index: Int) {
    let count = Self.refillMinutes
    let start = original.duration + Double(index * count * 60)
    duration = start + Double(count * 60)
    stock = Array(repeating: count / Loaf.allCases.count, count: Loaf.allCases.count)
    let key = (original.seed ?? 71) &+ (UInt64(index + 1) &* 0x9e37_79b9_7f4a_7c15)
    seed = key
    var random = BakeryRandom(seed: key)
    var guests = Guest.allCases.shuffled(using: &random)
    // Rotate the closing guest at each boundary so nobody immediately re-enters.
    let last = original.orders.last?.guest.rawValue ?? 0
    var previousGuest = Guest.allCases[(last + index) % Guest.allCases.count]
    let final = Guest.allCases[(last + index + 1) % Guest.allCases.count]
    var loaves = Loaf.allCases.flatMap { Array(repeating: $0, count: count / Loaf.allCases.count) }
    loaves.shuffle(using: &random)
    orders = loaves.enumerated().map { i, loaf in
      if guests.isEmpty { guests = Guest.allCases.shuffled(using: &random) }
      let guest: Guest
      if i == count - 1 {
        guest = final
      } else {
        let j =
          guests.firstIndex { $0 != previousGuest && (i != count - 2 || $0 != final) }
          ?? guests.startIndex
        guest = guests.remove(at: j)
      }
      previousGuest = guest
      return Order(guest: guest, items: [loaf], delivery: start + Double((i + 1) * 60))
    }
  }

  package func cumulativeSales(at elapsed: Double) -> Int {
    Int(batchStart / 60) + snapshot(at: elapsed).inventory.sold
  }

  /// Only 1...120 minutes are selectable. One loaf per minute. At 40 minutes the stock is 13 + 14 + 13.
  public init(minutes: Int, seed: UInt64) {
    let minutes = min(120, max(1, minutes))
    let duration = Double(minutes * 60)
    self.duration = duration
    self.seed = seed
    let side = minutes / 3
    let stock = [side + (minutes % 3 == 2 ? 1 : 0), side + (minutes % 3 > 0 ? 1 : 0), side]
    self.stock = stock
    var generator = BakeryRandom(seed: seed)
    var breads = Loaf.allCases.flatMap { kind in
      Array(repeating: kind, count: stock[kind.rawValue])
    }
    // A single croissant is reserved for the last customer.
    breads.remove(at: stock[0])
    breads.shuffle(using: &generator)
    var grouped = [[Loaf]]()
    while let first = breads.popLast() {
      var basket = [first]
      if !grouped.isEmpty, !breads.isEmpty, generator.unit() < 0.38 {
        basket.append(breads.removeLast())
      }
      grouped.append(basket)
    }
    grouped.append([.croissant])

    // Visitor arrivals vary, but the work budget is exact. A two-loaf order
    // is handed over together only when both minutes have been earned.
    var loaves = 0
    var shop = [Order]()
    var visitors = Guest.allCases
    for items in grouped {
      if visitors.isEmpty { visitors = Guest.allCases }
      if visitors.count == Guest.allCases.count {
        visitors.shuffle(using: &generator)
        if visitors.last == shop.last?.guest { visitors.swapAt(0, visitors.count - 1) }
      }
      let guest = visitors.removeLast()
      loaves += items.count
      shop.append(Order(guest: guest, items: items, delivery: Double(loaves * 60)))
    }
    orders = shop
  }

  public func snapshot(at elapsed: Double) -> ShopFrame {
    let now = min(duration, max(elapsed, 0))
    var inv = Inventory(baskets: stock)
    func frame(_ phase: Service, _ index: Int) -> ShopFrame {
      ShopFrame(inventory: inv, service: phase, next: index, time: now)
    }
    for (i, order) in orders.enumerated() {
      if now >= order.delivery {
        for item in order.items { inv.baskets[item.rawValue] -= 1 }
        inv.sold += order.items.count
        continue
      }
      if now < order.start { return frame(.idle, i) }
      if now < order.pickStart(0) { return frame(.hello, i) }
      for (j, loaf) in order.items.enumerated() where now >= order.grip(j) {
        inv.baskets[loaf.rawValue] -= 1
        if now < order.place(j) {
          inv.tongs = loaf
        } else if now < order.pack {
          inv.tray.append(loaf)
        } else {
          inv.bag.append(loaf)
        }
      }
      if now < order.ready {
        let item = order.items.indices.last(where: { now >= order.pickStart($0) }) ?? 0
        return frame(.picking(item), i)
      }
      if now < order.delivery - 4.0 { return frame(.ready, i) }
      if now < order.delivery - 2.05 { return frame(.bagging, i) }
      if now < order.offer { return frame(.payment, i) }
      return frame(.offering, i)
    }
    return frame(.closed, orders.count)
  }
}

// SplitMix64. A seed and a saved plan allow frame-for-frame replay and reliable tests.
package struct BakeryRandom: RandomNumberGenerator {
  private var seed: UInt64
  package init(seed: UInt64) { self.seed = seed }
  package mutating func next() -> UInt64 {
    seed &+= 0x9e37_79b9_7f4a_7c15
    var v = seed
    v = (v ^ (v >> 30)) &* 0xbf58_476d_1ce4_e5b9
    v = (v ^ (v >> 27)) &* 0x94d0_49bb_1331_11eb
    return v ^ (v >> 31)
  }
  package mutating func unit() -> Double { Double(next() >> 11) / 9_007_199_254_740_992 }
}
