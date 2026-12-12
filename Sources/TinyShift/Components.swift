import BakeryScene
import SwiftUI
import TinyShiftCore
import UserNotifications

extension Color {
  init(hex: UInt) {
    self.init(
      .sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
}

extension Market {
  var night: Bool { self == .evening }
  var paper: Color { Color(hex: night ? 0x202236 : 0xFFFAF1) }
  var ink: Color { Color(hex: night ? 0xFFF0DB : 0x493326) }
  var muted: Color { Color(hex: night ? 0xCEBCD0 : 0x806855) }
  var accent: Color { Color(hex: night ? 0xFFB788 : 0xAA4927) }
  var panel: Color { night ? Color.white.opacity(0.085) : Color.white.opacity(0.74) }
}

@MainActor enum Picture {
  private static var images = [String: NSImage]()
  static func load(_ name: String, pixelLimit: Int? = nil) -> Image {
    let key = "\(name)-\(pixelLimit ?? 0)"
    if images[key] == nil { images[key] = BakeryArt.image(name, pixelLimit: pixelLimit) }
    return Image(nsImage: images[key]!)
  }
}

extension View {
  @ViewBuilder
  func glassCapsule() -> some View {
    if #available(macOS 26.0, *) {
      self.glassEffect(.regular, in: Capsule())
    } else {
      self.background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.46)))
    }
  }

  @ViewBuilder
  func glassBox(radius: CGFloat) -> some View {
    if #available(macOS 26.0, *) {
      self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    } else {
      self.background(.thinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(.white.opacity(0.5)))
    }
  }
}

struct Pressure: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
      .opacity(configuration.isPressed ? 0.88 : 1)
      .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
      .contentShape(Rectangle())
  }
}

struct RoundAction: View {
  let symbol: String
  let title: String
  var size: CGFloat = 36
  var filled = false
  let action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: size * 0.43, weight: .semibold, design: .rounded))
        .frame(width: size, height: size)
        .background(Color.primary.opacity(over ? 0.13 : filled ? 0.055 : 0.001), in: Circle())
    }
    .buttonStyle(Pressure())
    .onHover { over = $0 }
    .help(title).accessibilityLabel(title)
  }
}

struct LoafMark: View {
  let size: CGFloat
  private static let croissant: NSImage = {
    guard
      let source = BakeryArt.image("Goods").cgImage(forProposedRect: nil, context: nil, hints: nil),
      let detail = source.cropping(to: CGRect(x: 423, y: 110, width: 411, height: 274))
    else { return NSImage(systemSymbolName: "basket", accessibilityDescription: nil)! }
    return NSImage(cgImage: detail, size: .zero)
  }()

  var body: some View {
    Image(nsImage: Self.croissant).resizable().interpolation(.high).scaledToFit()
      .frame(width: size, height: size * 0.8)
      .accessibilityHidden(true)
  }

  static func average(_ loaves: Double) -> String {
    let number = loaves.formatted(.number.precision(.fractionLength(0...1)))
    return "\(number) 个"
  }
}

struct TimerOptions: View {
  let mode: Mode
  @Binding var minutes: Int
  @Environment(\.dismiss) var dismiss
  @State private var raw: String
  @FocusState private var typing: Bool
  private var value: Int? {
    guard let result = Int(raw), (1...120).contains(result) else { return nil }
    return result
  }
  init(_ mode: Mode, minutes: Binding<Int>) {
    self.mode = mode
    _minutes = minutes
    _raw = State(initialValue: String(minutes.wrappedValue))
  }
  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Text("\(mode.name)时长").font(.headline)
        Spacer()
        RoundAction(symbol: "xmark", title: "取消", size: 23, filled: true) { dismiss() }
      }
      HStack(spacing: 16) {
        RoundAction(symbol: "minus", title: "减一分钟", filled: true) { step(-1) }
          .disabled(value == 1)
        TextField("1–120", text: $raw)
          .font(.system(size: 31, weight: .medium, design: .rounded))
          .textFieldStyle(.plain)
          .frame(width: 89)
          .multilineTextAlignment(.center)
          .accessibilityLabel("分钟")
          .focused($typing)
          .onAppear { typing = true }
          .onSubmit { save() }
        RoundAction(symbol: "plus", title: "加一分钟", filled: true) { step(1) }
          .disabled(value == 120)
      }
      HStack(spacing: 7) {
        ForEach(mode == .focus ? [15, 25, 40, 60] : [5, 10, 15, 20], id: \.self) { m in
          Button {
            raw = String(m)
          } label: {
            Text("\(m) 分").font(.system(size: 12, weight: .medium))
              .frame(maxWidth: .infinity).padding(.vertical, 8)
              .foregroundStyle(m == value ? Color.white : Color.primary)
              .background(
                m == value ? Color(hex: 0xA45332) : Color.secondary.opacity(0.12), in: Capsule())
          }.buttonStyle(Pressure())
        }
      }
      if value == nil {
        Text("请输入 1 到 120 之间的整数分钟").font(.caption).foregroundStyle(.orange)
      }
      Button(action: save) {
        Text("确定").frame(maxWidth: .infinity)
      }.controlSize(.large).buttonStyle(.borderedProminent)
        .tint(Color(hex: 0xAC512B)).disabled(value == nil).keyboardShortcut(.defaultAction)
    }
    .frame(width: 246).padding(21)
  }
  private func step(_ delta: Int) { raw = String(max(1, min(120, (value ?? minutes) + delta))) }
  private func save() {
    if let value {
      minutes = value
      dismiss()
    }
  }
}

struct PreferencesPanel: View {
  @EnvironmentObject var model: Model
  @State private var denied = false

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text("偏好设置").font(.system(size: 18, weight: .semibold))
      Toggle("开始后自动全屏", isOn: $model.autoExpand)
      HStack {
        Toggle("完成时播放提示音", isOn: $model.sound)
        Button("试听") { model.reminder.playCompletion() }
          .accessibilityLabel("试听完成提示音")
      }
      if model.reminder.supportsSystemAlerts {
        Toggle("使用系统通知", isOn: $model.notify)
      } else {
        Text("预览模式只在窗口右上角显示提醒。").font(.caption).foregroundStyle(.secondary)
      }
      if model.notify && denied {
        Text("系统通知已关闭，到点仍会出现应用内提示。").font(.caption).foregroundStyle(.secondary)
      }
      Toggle("未开张时每 20 分钟提醒", isOn: $model.openingReminders)
      Text("今日卖出第一个面包后，提醒就会停。")
        .font(.caption).foregroundStyle(.secondary)
      Toggle("减少环境动效", isOn: $model.calm)
      Divider()
      Text("动画帧率").font(.headline)
      PlaybackPicker(pace: $model.pace)
      Text("低能耗模式会减少绘制次数，计时和面包销量照常。")
        .font(.caption).foregroundStyle(.secondary)

    }
    .toggleStyle(.switch)
    .tint(Color(hex: 0x477F69))
    .controlSize(.small)
    .frame(width: 264).padding(23)
    .task {
      await model.reminder.updateStatus()
      denied = model.reminder.authorization == .denied
    }
  }
}

struct PlaybackPicker: View {
  @Binding var pace: PlaybackRate
  var body: some View {
    Picker("动画帧率", selection: $pace) {
      Text("低能耗 · \(PlaybackRate.economy.rawValue) 帧").tag(PlaybackRate.economy)
      Text("正常模式 · \(PlaybackRate.normal.rawValue) 帧").tag(PlaybackRate.normal)
    }
    .pickerStyle(.segmented).labelsHidden()
  }
}
