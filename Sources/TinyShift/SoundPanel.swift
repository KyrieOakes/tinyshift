import SwiftUI
import TinyShiftCore

struct SoundButton: View {
  @EnvironmentObject private var model: Model
  @State private var open = false
  let size: CGFloat
  var filled = true

  var body: some View {
    let symbol = model.mix.silent ? "speaker.slash.fill" : "music.note.list"
    RoundAction(symbol: symbol, title: "音乐与音效", size: size, filled: filled) {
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

  private var market: Market { model.session?.market ?? model.market }
  private var canSample: Bool { model.session == nil && !model.preview }
  private var currentTrack: BakerySound { model.mix.track ?? .theme(for: market) }
  private var followsScene: Bool { model.mix.track == nil }

  var body: some View {
    VStack(spacing: 15) {
      HStack(spacing: 10) {
        Text("面包房音乐").font(.system(size: 16, weight: .semibold))
        Spacer()
        Button {
          model.mix.track = nil
        } label: {
          Label("跟随场景", systemImage: followsScene ? "checkmark.circle.fill" : "photo")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(followsScene ? market.accent : market.muted)
            .padding(.horizontal, 8).frame(height: 25)
            .background(market.accent.opacity(followsScene ? 0.105 : 0), in: Capsule())
        }
        .buttonStyle(Pressure())
        .accessibilityAddTraits(followsScene ? .isSelected : [])
        .help("春日播放《糖霜初雪》，黄昏播放《窗边暖灯》")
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
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14
      ) {
        ForEach(BakerySound.playlist, id: \.self) { song in
          if let info = song.musicInfo {
            SongButton(
              title: info.title, style: info.style, cover: info.cover, market: market,
              selected: song == currentTrack
            ) {
              model.mix.track = song
            }
          }
        }
      }
      Divider()
      HStack(spacing: 0) {
        Toggle("背景音乐", isOn: $model.mix.music).help("切换音乐不会改变计时")
        Spacer()
        Toggle("动作音效", isOn: $model.mix.effects).help("夹面包、落盘、装袋与递袋")
      }
      .font(.system(size: 13, weight: .medium))
      .toggleStyle(.switch).controlSize(.small).tint(Color(hex: 0xBA5937))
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
      .help("完成提示音可在偏好设置中单独调整")
    }
    .foregroundStyle(market.ink)
    .frame(width: 300)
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

}

private struct SongButton: View {
  let title: String
  let style: String
  let cover: Int
  let market: Market
  let selected: Bool
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      VStack(spacing: 0) {
        // Load the shared sheet once at Retina size. Inset the viewport by one
        // point on all sides to keep the adjoining cover out of the sampler.
        Picture.load("MusicCovers", pixelLimit: 576)
          .resizable().interpolation(.high)
          .frame(width: 258, height: 172)
          .offset(x: -CGFloat(cover % 3) * 86 - 1, y: -CGFloat(cover / 3) * 86 - 1)
          .frame(width: 84, height: 84, alignment: .topLeading)
          .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
          .overlay(alignment: .bottomTrailing) {
            if selected {
              Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color(hex: 0xB84D28), in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
                .padding(6)
            }
          }
          .padding(3)
          .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
              .strokeBorder(market.accent.opacity(selected ? 1 : hovering ? 0.42 : 0), lineWidth: 2)
          }
        Text(title)
          .font(.system(size: 13, weight: selected ? .semibold : .medium))
          .foregroundStyle(selected ? market.accent : market.ink)
          .padding(.top, 4)
        Text(style)
          .font(.system(size: 11)).foregroundStyle(market.muted)
          .padding(.top, 2)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(Pressure())
    .onHover { hovering = $0 }
    .accessibilityLabel("\(title)，\(style)")
    .accessibilityAddTraits(selected ? .isSelected : [])
    .help("选择《\(title)》，在两个场景中都使用这首配乐")
  }
}
