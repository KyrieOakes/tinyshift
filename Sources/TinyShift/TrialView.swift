import BakeryScene
import SwiftUI
import TinyShiftCore

extension Guest {
  fileprivate var nickname: String {
    switch self {
    case .bear: return "小熊"
    case .duck: return "小鸭"
    case .raccoon: return "浣熊"
    case .hedgehog: return "小刺猬"
    }
  }
}

struct TrialView: View {
  @EnvironmentObject private var model: Model
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var section = TrialClip.Section.first
  @State private var guest = Guest.bear
  @State private var origin: Date? = Date()
  @State private var offset: TimeInterval = 0

  private var clip: TrialClip { TrialClip(market: model.market, section: section, guest: guest) }

  var body: some View {
    let clip = clip
    return ZStack {
      FullBleed(market: model.market) {
        SceneCanvas(
          market: model.market, plan: clip.plan, rate: model.pace, calm: model.calm || reduced,
          freeze: origin == nil, trial: clip
        ) { clip.start + playhead() }
      }.id(clip.id)
      VStack(alignment: .leading, spacing: 11) {
        HStack {
          Text("试营业").font(.system(size: 17, weight: .semibold))
          Spacer()
          Text("不计入统计").font(.caption).foregroundStyle(.secondary)
          SoundButton(size: 26)
          RoundAction(symbol: "xmark", title: "回到主页", size: 26, filled: true) {
            model.preview = false
          }.keyboardShortcut(.escape, modifiers: [])
        }
        Picker("试营业片段", selection: $section) {
          Text("第一单").tag(TrialClip.Section.first)
          Text("最后一单").tag(TrialClip.Section.last)
          Text("街市一分钟").tag(TrialClip.Section.minute)
        }.labelsHidden().pickerStyle(.segmented)
          .onChange(of: section) { _, selected in
            switch selected {
            case .first: guest = .bear
            case .last: guest = .hedgehog
            case .minute: guest = model.market.night ? .hedgehog : .duck
            }
            replay()
          }
        Picker("顾客", selection: $guest) {
          ForEach(Guest.allCases, id: \.self) { buyer in Text(buyer.nickname).tag(buyer) }
        }.labelsHidden().pickerStyle(.segmented)
          .onChange(of: guest) { _, _ in replay() }
        PlaybackPicker(pace: $model.pace)
        TimelineView(.animation(minimumInterval: model.pace.interval, paused: origin == nil)) {
          _ in
          let current = playhead()
          VStack(spacing: 3) {
            HStack {
              Text(clip.phase(current)).fontWeight(.medium)
              Spacer()
              Group {
                if section == .minute {
                  Text(Session.countdown(max(0, clip.delivery - current))).monospacedDigit()
                    .accessibilityLabel("距售罄还剩 \(max(0, Int(ceil(clip.delivery - current)))) 秒")
                } else {
                  Text("\(Int(current.rounded())) / \(Int(clip.length.rounded())) 秒")
                    .monospacedDigit()
                }
              }.foregroundStyle(.secondary)
            }.font(.system(size: 12))
            Slider(value: Binding(get: { current }, set: { stop(at: $0) }), in: 0...clip.length)
              .accessibilityLabel("查看任意动作").tint(model.market.accent)
            HStack(spacing: 8) {
              RoundAction(symbol: "arrow.counterclockwise", title: "重新试营业", size: 32) { replay() }
              Spacer()
              RoundAction(symbol: "backward.frame.fill", title: "上一帧", size: 30) {
                stop(at: playhead() - model.pace.interval)
              }.keyboardShortcut(.leftArrow, modifiers: [])
              RoundAction(
                symbol: origin == nil ? "play.fill" : "pause.fill",
                title: origin == nil ? "继续" : "暂停", size: 36, filled: true
              ) {
                if origin == nil {
                  play(from: offset >= clip.length - 0.001 ? 0 : offset)
                } else {
                  stop(at: playhead())
                }
              }.keyboardShortcut(.space, modifiers: [])
              RoundAction(symbol: "forward.frame.fill", title: "下一帧", size: 30) {
                stop(at: playhead() + model.pace.interval)
              }.keyboardShortcut(.rightArrow, modifiers: [])
              Spacer()
              RoundAction(symbol: "basket", title: "跳到夹取", size: 32) { play(from: clip.pick - 0.5) }
            }
          }
        }
      }
      .frame(width: 272).padding(18).glassBox(radius: 27)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
      .padding(.top, 51).padding(.trailing, 30)
      .environment(\.colorScheme, model.market.night ? .dark : .light)
    }
    .ignoresSafeArea()
    .onDisappear { if model.session == nil { model.audio.stop() } }
    .task(id: origin) {
      guard let origin, model.preview, !Task.isCancelled else { return }
      let start = clip.start + offset
      model.audio.play(market: clip.market, plan: clip.plan, until: clip.start + clip.length) {
        start + max(0, Date().timeIntervalSince(origin))
      }
      do { try await Task.sleep(for: .seconds(max(0, clip.length - playhead()))) } catch { return }
      stop(at: clip.length)
    }
  }
  /// Keyboard shortcuts can outlive the body in which they were registered.
  /// Read SwiftUI state when the command fires instead of capturing the original start date.
  private func playhead() -> Double {
    let running = origin.map { max(0, Date().timeIntervalSince($0)) } ?? 0
    return min(clip.length, offset + running)
  }
  private func stop(at t: Double) {
    model.audio.stop()
    origin = nil
    offset = max(0, min(t, clip.length))
  }
  private func play(from t: Double) {
    offset = max(0, t)
    origin = Date()
  }
  private func replay() { play(from: 0) }
}
