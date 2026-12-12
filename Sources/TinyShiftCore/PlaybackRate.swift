/// Rendering and stepping only. Order times and the session clock are always in seconds.
public enum PlaybackRate: Int, CaseIterable, Sendable {
  case economy = 4
  case normal = 24

  /// Keep an explicit low-power choice. Old 12 fps preferences follow normal mode.
  public init(stored: Int) {
    self = Self(rawValue: stored) ?? .normal
  }

  public var interval: Double { 1.0 / Double(rawValue) }
}
