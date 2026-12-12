import BakeryScene
import SwiftUI

/// The two portraits sit behind the top edge, like the bakers peeking over the sign.
struct BakeryNotice: View {
  let board: Model.Board
  @EnvironmentObject private var model: Model
  private var isBreak: Bool { board == .longBreak }
  private var ink: Color { Color(hex: 0x5D331F) }
  private var accent: Color { Color(hex: isBreak ? 0x357264 : 0xB04A24) }
  private static let portraits: [NSImage] = {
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

  var body: some View {
    ZStack {
      Color(hex: 0x281711).opacity(0.42)
        .ignoresSafeArea()
        .onTapGesture { model.dismissBoard() }
        .accessibilityHidden(true)
      VStack(spacing: -24) {
        Image(nsImage: Self.portraits[isBreak ? 0 : 1])
          .resizable().interpolation(.high).scaledToFit()
          .frame(width: 194, height: 194)
          .accessibilityHidden(true)
        VStack(spacing: 0) {
          Text(isBreak ? "现在就休息吗？" : "该学习啦！")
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
          .font(.system(size: 15, weight: .semibold, design: .rounded))
          .buttonStyle(Pressure())
          .padding(.top, 24)
        }
        .padding(.horizontal, 32).padding(.vertical, 34)
        .frame(width: 382)
        .background { plaque }
        .overlay(alignment: .topTrailing) {
          RoundAction(symbol: "xmark", title: "关闭公告", size: 25) {
            model.dismissBoard()
          }
          .foregroundStyle(ink.opacity(0.72))
          .keyboardShortcut(.cancelAction)
          .padding(17)
        }
      }
      .compositingGroup()
      .shadow(color: .black.opacity(0.20), radius: 24, y: 12)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isModal)
    }
    .environment(\.colorScheme, .light)
  }

  private var message: String {
    if !isBreak { return "还有这么多面包没卖呢，\n来陪小柏一起开张吧！" }
    if model.focusMinutes == model.restMinutes {
      return "学习和休息都是 \(model.restMinutes) 分钟哦，\n要继续休息吗？"
    }
    return "学习 \(model.focusMinutes) 分钟，休息 \(model.restMinutes) 分钟。\n这回休息比学习还长哦！"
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
