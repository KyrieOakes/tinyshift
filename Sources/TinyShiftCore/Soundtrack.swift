import Foundation

public enum SoundChannel: String, CaseIterable, Sendable {
  case music, effects, voices
}

public enum BakerySound: String, CaseIterable, Codable, Sendable {
  case sugarSnow = "SugarSnow"
  case lamplight = "Lamplight"
  case tongs = "Tongs"
  case tray = "Tray"
  case paper = "Paper"
  case coin = "Coin"
  case handOver = "HandOver"
  case tomatoHello = "TomatoHello"
  case tomatoReply = "TomatoReply"
  case tomatoHum = "TomatoHum"
  case baiHello = "BaiHello"
  case baiReply = "BaiReply"
  case baiThanks = "BaiThanks"

  public var channel: SoundChannel {
    switch self {
    case .sugarSnow, .lamplight: return .music
    case .tongs, .tray, .paper, .coin, .handOver: return .effects
    default: return .voices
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
  public let music: BakerySound
  public let cues: [SoundCue]

  public init(market: Market, plan: MarketPlan?) {
    music = market == .spring ? .sugarSnow : .lamplight
    guard let plan else {
      cues = []
      return
    }
    var notes: [SoundCue] = [SoundCue(0.68, .tomatoHum), SoundCue(1.56, .baiReply)]
    for (i, order) in plan.orders.enumerated() {
      let bookend = i == 0 || i == plan.orders.count - 1
      let bright = (order.guest.rawValue + i).isMultiple(of: 2)
      // Leave quiet orders between exchanges during long focus sessions.
      if bookend || i % 3 == 0 {
        notes.append(SoundCue(order.start + 0.05, bookend || bright ? .baiHello : .baiReply))
        notes.append(SoundCue(order.start + 0.94, bright ? .tomatoHello : .tomatoReply))
      } else if i % 3 == 1 {
        notes.append(SoundCue(order.start + 0.42, .baiReply))
      }
      for index in order.items.indices {
        notes.append(SoundCue(order.grip(index), .tongs))
        notes.append(SoundCue(order.place(index), .tray))
      }
      notes.append(SoundCue(order.pack - 0.14, .paper))
      notes.append(SoundCue(order.paid, .coin))
      notes.append(SoundCue(order.offer + 0.12, .handOver))
      if bookend || i % 4 == 2 {
        notes.append(SoundCue(order.offer + 0.20, .baiThanks))
      }
    }
    cues = notes
  }
}
