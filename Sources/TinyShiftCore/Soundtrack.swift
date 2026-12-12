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
  case morningPages = "MorningPages"
  case wheatPath = "WheatPath"
  case cornerLatte = "CornerLatte"
  case cloudDrift = "CloudDrift"
  case tongs = "Tongs"
  case tray = "Tray"
  case paper = "Paper"
  case handOver = "HandOver"

  /// Covers occupy a 3 × 2 sheet, numbered left to right from the top left.
  public var musicInfo: (title: String, style: String, cover: Int)? {
    switch self {
    case .sugarSnow: return ("糖霜初雪", "圣诞八音盒", 0)
    case .lamplight: return ("窗边暖灯", "圣诞小夜曲", 1)
    case .morningPages: return ("窗台晨光", "轻柔钢琴", 2)
    case .wheatPath: return ("麦田小径", "木吉他指弹", 3)
    case .cornerLatte: return ("街角拿铁", "轻爵士", 4)
    case .cloudDrift: return ("云朵慢行", "环境音乐", 5)
    case .tongs, .tray, .paper, .handOver: return nil
    }
  }

  public static let playlist = allCases.filter { $0.musicInfo != nil }

  public static func theme(for market: Market) -> BakerySound {
    market == .spring ? .sugarSnow : .lamplight
  }

  public var channel: SoundChannel { musicInfo == nil ? .effects : .music }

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

  public init(market: Market, plan: MarketPlan?, track: BakerySound? = nil) {
    if let track, track.channel == .music {
      music = track
    } else {
      music = BakerySound.theme(for: market)
    }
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
      notes.append(SoundCue(order.offer + 0.12, .handOver))
    }
    cues = notes
  }
}
