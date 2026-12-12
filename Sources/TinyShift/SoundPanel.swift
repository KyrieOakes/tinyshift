import SwiftUI
import TinyShiftCore

struct SoundButton: View {
  @EnvironmentObject private var model: Model
  @State private var open = false
  let size: CGFloat
  var filled = true

  var body: some View {
    let symbol = model.mix.silent ? "speaker.slash.fill" : "speaker.wave.2.fill"
    RoundAction(symbol: symbol, title: "面包房声音", size: size, filled: filled) {
      open.toggle()
    }
    .accessibilityValue(model.mix.silent ? "已静音" : "已开启")
    .popover(isPresented: $open, arrowEdge: .bottom) {
      SoundPanel().environmentObject(model)
    }
  }
}

struct SoundPanel: View {
  @EnvironmentObject private var model: Model
  @State private var audition = false

  private var market: Market { model.market }
  private var canSample: Bool { model.session == nil && !model.preview }

  var body: some View {
    VStack(spacing: 13) {
      HStack {
        Text("面包房声音").font(.system(size: 16, weight: .semibold))
        Spacer()
        if canSample {
          Button {
            if audition { stopSample() } else { audition = true }
          } label: {
            HStack(spacing: 5) {
              Image(systemName: audition ? "stop.fill" : "play.fill").font(.system(size: 9))
              Text(audition ? "停止" : "试听")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(market.accent)
            .padding(.horizontal, 11).frame(height: 25)
            .background(market.accent.opacity(0.105), in: Capsule())
          }
          .buttonStyle(Pressure())
          .disabled(model.mix.silent && !audition)
          .help("试听一单面包的声音，不计入统计")
        }
      }
      Divider()
      channel(
        "背景音乐", detail: market.night ? "窗边暖灯" : "糖霜初雪", icon: "music.note", on: $model.mix.music)
      channel("动作音效", detail: "夹面包、装袋与递袋", icon: "basket.fill", on: $model.mix.effects)
      Divider()
      HStack(spacing: 9) {
        RoundAction(
          symbol: model.mix.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill",
          title: model.mix.volume == 0 ? "恢复面包房音量" : "面包房静音", size: 26
        ) {
          model.mix.toggleMute()
        }
        Slider(value: $model.mix.volume, in: 0...1)
          .controlSize(.small).tint(market.accent).accessibilityLabel("面包房音量")
        Text("\(Int((model.mix.volume * 100).rounded()))%")
          .monospacedDigit().font(.caption).frame(width: 38, alignment: .trailing)
      }
      Text("完成提示音可在偏好设置中单独调整。")
        .font(.system(size: 11)).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .foregroundStyle(market.ink)
    .frame(width: 242)
    .padding(18)
    .background(market.paper.opacity(0.90))
    .environment(\.colorScheme, market.night ? .dark : .light)
    .task(id: audition) {
      guard audition, canSample, !Task.isCancelled else { return }
      // Excerpt from one real order. This does not start a session or arm an alert.
      let plan = MarketPlan(minutes: 1, seed: 71)
      let start = plan.orders[0].start - 0.55
      let length = plan.duration + 0.45 - start
      let origin = model.clock.now
      model.audio.play(market: market, plan: plan, until: start + length) { [clock = model.clock] in
        start + clock.now.timeIntervalSince(origin)
      }
      do { try await Task.sleep(for: .seconds(length)) } catch { return }
      stopSample()
    }
    .onDisappear { stopSample() }
  }

  private func stopSample() {
    if audition && canSample { model.audio.stop() }
    audition = false
  }

  private func channel(_ title: String, detail: String, icon: String, on: Binding<Bool>)
    -> some View
  {
    Toggle(isOn: on) {
      HStack(spacing: 10) {
        Image(systemName: icon).font(.system(size: 15, weight: .medium))
          .foregroundStyle(on.wrappedValue ? market.accent : market.muted)
          .frame(width: 34, height: 34)
          .background(market.accent.opacity(on.wrappedValue ? 0.105 : 0.045), in: Circle())
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(title).font(.system(size: 13, weight: .medium))
          Text(detail).font(.system(size: 11)).foregroundStyle(market.muted)
        }
        Spacer()
      }
    }
    .toggleStyle(.switch).controlSize(.small).tint(Color(hex: 0xBA5937))
    .accessibilityLabel(title)
    .accessibilityHint(detail)
  }
}
