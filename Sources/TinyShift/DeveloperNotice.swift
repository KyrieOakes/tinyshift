import SwiftUI
import TinyShiftCore

struct DeveloperNotice: View {
  @EnvironmentObject private var model: Model
  let panel: Model.DeveloperPanel
  private let ink = Color(hex: 0x5D331F)
  private let cinnamon = Color(hex: 0xAC4825)
  private let mint = Color(hex: 0x326F5E)
  private let berry = Color(hex: 0xA13632)

  var body: some View {
    switch panel {
    case .trialHint:
      BakeryPlaque(
        portrait: .developer, title: "这里是开发者测试模式哦！",
        message: "想和番茄一起试营业吗？\n点主页左上角的狐狸头像，再选「确定」吧。",
        dismiss: model.dismissDeveloperPanel
      ) {
        pill("知道啦", color: cinnamon, action: model.dismissDeveloperPanel)
          .keyboardShortcut(.defaultAction)
      }
    case .enter:
      BakeryPlaque(
        portrait: .question, title: "进入开发者模式吗？",
        message: "可以试营业，也能清理本机数据。\n清除前，番茄会再跟你确认一次。",
        dismiss: model.dismissDeveloperPanel
      ) {
        HStack(spacing: 12) {
          pill("取消", action: model.dismissDeveloperPanel)
          pill("确定", color: cinnamon, action: model.enterDeveloperMode)
            .keyboardShortcut(.defaultAction)
        }
      }
    case .tools:
      BakeryPlaque(
        portrait: .developer, title: "开发者模式",
        message: "点左上角的狐狸头像可以再次打开。", compact: true,
        dismiss: model.dismissDeveloperPanel
      ) {
        VStack(spacing: 9) {
          option(
            "清空全部数据", detail: "清空所有记录并恢复默认设置", symbol: "trash",
            accent: berry, action: model.askToClearAll)
          option(
            "清除今天的数据", detail: "保留其他日期的记录和设置", symbol: "calendar",
            accent: cinnamon, action: model.askToClearToday)
          option(
            "试营业", detail: "看看小动物们怎么卖面包，不计入统计", symbol: "play.fill",
            accent: mint, action: model.requestTrial)
        }
      }
    case .confirm(let scope):
      let all = scope == .all
      BakeryPlaque(
        portrait: .question, title: all ? "清空全部数据吗？" : "只清除今天的数据吗？",
        message: warning(scope), dismiss: model.dismissDeveloperPanel
      ) {
        HStack(spacing: 12) {
          pill("取消", action: model.dismissDeveloperPanel)
          // Return is deliberately not a shortcut for erasing local records.
          pill(all ? "确认清空全部" : "仅清除今天", color: berry, role: .destructive) {
            model.confirmClear(scope)
          }
        }
      }
    case .cleared(let scope):
      let all = scope == .all
      BakeryPlaque(
        portrait: .developer, title: all ? "全部数据已清空" : "今天的数据已清除",
        message: all ? "已恢复默认设置，开发者模式已关闭。" : "其他日期的记录和设置都还在哦。",
        dismiss: model.dismissDeveloperPanel
      ) {
        pill("回到主页", color: mint, action: model.dismissDeveloperPanel)
          .keyboardShortcut(.defaultAction)
      }
    }
  }

  private func warning(_ scope: Model.ClearScope) -> String {
    switch scope {
    case .all:
      return "所有学习记录和销量都会清空，\n偏好设置会恢复默认，开发者模式会关闭。\n清空后无法撤销。"
    case .today(let day):
      let cal = Calendar.current
      let date =
        "\(cal.component(.month, from: day.start)) 月 \(cal.component(.day, from: day.start)) 日"
      return "将清除 \(date)的学习时长、面包和轮次。\n保留其他日期的记录和设置。\n清除后无法撤销。"
    }
  }

  private func option(
    _ title: String, detail: String, symbol: String, accent: Color, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: symbol)
          .font(.system(size: 16, weight: .semibold)).foregroundStyle(accent)
          .frame(width: 37, height: 37).background(accent.opacity(0.10), in: Circle())
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
          Text(detail).font(.system(size: 12)).foregroundStyle(Color(hex: 0x7E5743))
        }
        Spacer(minLength: 0)
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
          .foregroundStyle(accent).accessibilityHidden(true)
      }
      .padding(.horizontal, 13).frame(height: 60)
      .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 15))
      .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(accent.opacity(0.16)))
    }
    .accessibilityLabel(title).accessibilityHint(detail)
  }

  private func pill(
    _ title: String, color: Color? = nil, role: ButtonRole? = nil, action: @escaping () -> Void
  ) -> some View {
    Button(role: role, action: action) {
      Text(title).foregroundStyle(color == nil ? ink : .white)
        .frame(maxWidth: .infinity, minHeight: 42)
        .background(color ?? Color(hex: 0xF6E6D0), in: Capsule())
    }
  }
}

struct DeveloperExitButton: View {
  @EnvironmentObject private var model: Model
  var body: some View {
    Button(action: model.closeDeveloperMode) {
      Label("关闭开发者模式", systemImage: "xmark.circle.fill")
        .font(.system(size: 12, weight: .semibold))
        .fixedSize().padding(.horizontal, 12).frame(height: 30)
        .foregroundStyle(Color(hex: 0x8D3F22))
        .background(Color(hex: 0xFFF2DC), in: Capsule())
        .overlay(Capsule().strokeBorder(Color(hex: 0xCD8651).opacity(0.40)))
        .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
    }
    .buttonStyle(Pressure())
    .help("关闭开发者模式并锁定试营业")
  }
}
