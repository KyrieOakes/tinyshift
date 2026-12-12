import Foundation

public enum SoundChannel: String, CaseIterable, Sendable {
  case music, effects

  package var relativeGain: Float {
    switch self {
    case .music: return 0.44
    case .effects: return 1
    }
  }
}

public enum BakerySound: String, CaseIterable, Codable, Sendable {
  case sugarSnow = "SugarSnow"
  case lamplight = "Lamplight"
  case tongs = "Tongs"
  case tray = "Tray"
  case paper = "Paper"
  case coin = "Coin"
  case handOver = "HandOver"

  public var channel: SoundChannel {
    switch self {
    case .sugarSnow, .lamplight: return .music
    case .tongs, .tray, .paper, .coin, .handOver: return .effects
    }
  }

  public var fileExtension: String { channel == .music ? "m4a" : "wav" }
}

public struct SoundCue: Codable, Equatable, Sendable {
  public let at: TimeInterval
  public let sound: BakerySound

  init(_ at: TimeInterval, _ sound: BakerySound) {
    self.at = at
    self.sound = sound
  }
}

/// Relative to effective session time. No frame rate, live players or timers here.
/// Rehearsals and the real timer use exactly the same recorded orders.
public struct Soundtrack: Equatable, Encodable, Sendable {
  package static let defaultVolume = 0.75
  package static let fadeIn = 0.34
  package static let fadeOut = 1.35
  public let music: BakerySound
  public let cues: [SoundCue]

  public init(market: Market, plan: MarketPlan?) {
    music = market == .spring ? .sugarSnow : .lamplight
    guard let plan else {
      cues = []
      return
    }
    var notes: [SoundCue] = []
    for order in plan.orders {
      for index in order.items.indices {
        notes.append(SoundCue(order.grip(index), .tongs))
        notes.append(SoundCue(order.place(index), .tray))
      }
      notes.append(SoundCue(order.pack - 0.14, .paper))
      notes.append(SoundCue(order.paid, .coin))
      notes.append(SoundCue(order.offer + 0.12, .handOver))
    }
    cues = notes
  }
}
