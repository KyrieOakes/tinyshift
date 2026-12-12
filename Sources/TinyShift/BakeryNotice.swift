import BakeryScene
import SwiftUI

/// The bakers peek over the same stitched sign for reminders and developer controls.
enum BakeryPortrait { case question, opening, developer }

struct BakeryNotice: View {
  let board: Model.Board
  @EnvironmentObject private var model: Model
  private var isBreak: Bool { board == .longBreak }
  private var ink: Color { Color(hex: 0x5D331F) }
  private var accent: Color { Color(hex: isBreak ? 0x357264 : 0xB04A24) }
  var body: some View {
    BakeryPlaque(
      portrait: isBreak ? .question : .opening,
      title: isBreak ? "现在就休息吗？" : "该学习啦！",
      message: message, dismiss: model.dismissBoard
    ) {
      HStack(spacing: 12) {
        Button {
          if isBreak { model.adjustBreak() } else { model.dismissBoard() }
        } label: {
          Text(isBreak ? "调整" : "稍后再说")
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(Color(hex: 0xF6E6D0), in: Capsule())
        }
        Button(action: model.confirmBoard) {
          Text(isBreak ? "确认休息" : "开始学习")
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(accent, in: Capsule())
            .shadow(color: accent.opacity(0.23), radius: 5, y: 3)
        }
        .keyboardShortcut(.defaultAction)
      }
    }
  }

  private var message: String {
    if !isBreak { return "还有这么多面包没卖呢，\n来陪小柏一起开张吧！" }
    if model.focusMinutes == model.restMinutes {
      return "学习和休息都是 \(model.restMinutes) 分钟哦，\n要继续休息吗？"
    }
    return "学习 \(model.focusMinutes) 分钟，休息 \(model.restMinutes) 分钟。\n这回休息比学习还长哦！"
  }
}

private enum NoticeArt {
  static let portraits: [NSImage] = {
    let sheet = BakeryArt.image("Notices")
    guard let cg = sheet.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
      return [sheet, sheet]
    }
    let side = cg.width / 2
    return (0...1).map { index in
      let rect = CGRect(x: index * side, y: 0, width: side, height: cg.height)
      guard let crop = cg.cropping(to: rect) else { return sheet }
      return NSImage(cgImage: crop, size: .zero)
    }
  }()
}

struct BakeryPlaque<Actions: View>: View {
  let portrait: BakeryPortrait
  let title: String
  let message: String
  var compact = false
  let dismiss: () -> Void
  @ViewBuilder let actions: () -> Actions
  private var ink: Color { Color(hex: 0x5D331F) }
  private var portraitSize: CGFloat { compact ? 150 : 194 }

  private var image: Image {
    switch portrait {
    case .developer: return Picture.load("DeveloperFox", pixelLimit: 420)
    case .opening: return Image(nsImage: NoticeArt.portraits[1])
    case .question: return Image(nsImage: NoticeArt.portraits[0])
    }
  }

  var body: some View {
    ZStack {
      Color(hex: 0x281711).opacity(0.42)
        .ignoresSafeArea()
        .onTapGesture(perform: dismiss)
        .accessibilityHidden(true)
      VStack(spacing: -24) {
        image
          .resizable().interpolation(.high).scaledToFit()
          .frame(width: portraitSize, height: portraitSize)
          .accessibilityHidden(true)
        VStack(spacing: 0) {
          Text(title)
            .font(.system(size: 25, weight: .bold, design: .rounded))
            .foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
          Text(message)
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .foregroundStyle(Color(hex: 0x805743))
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 11)
          actions()
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .buttonStyle(Pressure())
            .padding(.top, compact ? 15 : 24)
        }
        .padding(.horizontal, 32).padding(.vertical, compact ? 26 : 34)
        .frame(width: compact ? 400 : 382)
        .background { plaque }
        .overlay(alignment: .topTrailing) {
          RoundAction(symbol: "xmark", title: "关闭公告", size: 25, action: dismiss)
            .foregroundStyle(ink.opacity(0.72))
            .keyboardShortcut(.cancelAction)
            .padding(17)
        }
      }
      .compositingGroup()
      .shadow(color: .black.opacity(0.20), radius: 24, y: 12)
      .accessibilityElement(children: .contain)
    }
    .environment(\.colorScheme, .light)
  }

  private var plaque: some View {
    let panel = RoundedRectangle(cornerRadius: 28, style: .continuous)
    return
      panel
      .fill(
        LinearGradient(
          colors: [Color(hex: 0xFFFAED), Color(hex: 0xFFF4E1)],
          startPoint: .top, endPoint: .bottom)
      )
      .overlay(panel.strokeBorder(Color(hex: 0xFFE4B7), lineWidth: 3))
      .overlay {
        panel.inset(by: 9)
          .stroke(
            Color(hex: 0xCA8B55).opacity(0.52),
            style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [4, 4]))
      }
      .background(panel.fill(Color(hex: 0xB86935)).offset(y: 4))
      .background(panel.fill(Color(hex: 0xE3A762)).padding(-3))
  }
}
