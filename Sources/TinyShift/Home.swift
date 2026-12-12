import AppKit
import BakeryScene
import SwiftUI
import TinyShiftCore

struct Home: View {
  @EnvironmentObject var model: Model
  @State private var weekOffset = 0
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Namespace private var nav
  @Namespace private var selection

  var market: Market { model.market }
  var body: some View {
    GeometryReader { geometry in
      let width = min(1220, geometry.size.width - 76)
      let space = min(34, max(14, geometry.size.height * 0.032))
      let box = min(width, (geometry.size.height - 156 - 2 * space) * 2.15 + 24)
      VStack(spacing: space) {
        HStack(spacing: model.developerMode ? 12 : 16) {
          HStack(spacing: 11) {
            Button(action: model.tapLogo) {
              Picture.load("AppIcon", pixelLimit: 144).resizable().interpolation(.high)
                .frame(width: 56, height: 56)
            }
            .buttonStyle(Pressure())
            .accessibilityLabel("TinyShift 狐狸头像")
            .help(model.developerMode ? "打开开发者工具" : "进入开发者模式")
            if !(model.developerMode && model.page == .stats && box < 860) {
              VStack(alignment: .leading, spacing: 3) {
                Text("TinyShift").font(.custom("Georgia-Bold", size: 28)).tracking(-0.55)
                Text(Market.shopName).font(.system(size: 12, weight: .medium))
                  .tracking(1.4).foregroundStyle(market.muted)
              }
            }
          }.fixedSize()
          Spacer(minLength: 0)
          if model.developerMode {
            DeveloperExitButton().opacity(model.developerPanel == nil ? 1 : 0)
          }
          if model.page == .home { scenePicker } else { WeekPicker(offset: $weekOffset) }
          SoundButton(size: 38)
          RoundAction(symbol: "gearshape", title: "偏好设置", size: 38, filled: true) {
            model.settingsOpen.toggle()
          }
          .popover(isPresented: $model.settingsOpen, arrowEdge: .bottom) {
            PreferencesPanel().environmentObject(model)
          }
        }.frame(height: 62)
        if model.page == .home {
          HStack(spacing: 24) {
            StartCard(mode: .focus, minutes: $model.focusMinutes) { model.start(.focus) }
            StartCard(mode: .rest, minutes: $model.restMinutes) { model.start(.rest) }
          }
          .frame(width: box)
          .frame(maxHeight: min((box - 24) * 0.53, geometry.size.height - 156 - 2 * space))
          .transition(.opacity)
        } else {
          WeekView(weekOffset: weekOffset)
            .frame(
              maxWidth: box,
              maxHeight: min((box - 24) * 0.53, geometry.size.height - 156 - 2 * space)
            )
            .transition(.opacity)
        }
        bottom.frame(height: 56)
      }
      .frame(width: box)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .padding(.top, 23).padding(.bottom, 15)
    }
    .foregroundStyle(market.ink)
    .background {
      LinearGradient(
        colors: market.night
          ? [Color(hex: 0x222039), Color(hex: 0x303148), Color(hex: 0x222436)]
          : [Color(hex: 0xFFF8EC), Color(hex: 0xFCFAF4), Color(hex: 0xF4F1E6)],
        startPoint: .topLeading, endPoint: .bottomTrailing
      )
      .ignoresSafeArea()
    }
    .preferredColorScheme(market.night ? .dark : .light)
  }

  private var scenePicker: some View {
    HStack(spacing: 3) {
      ForEach(Market.allCases) { option in
        let selected = market == option
        Button {
          withAnimation(reduced ? nil : .spring(duration: 0.32)) { model.market = option }
        } label: {
          HStack(spacing: 8) {
            Picture.load(BakeryArt.backdrop(option), pixelLimit: 120).resizable().aspectRatio(
              contentMode: .fill
            )
            .frame(width: 31, height: 31)
            .clipShape(Circle())
            .overlay(Circle().stroke(.white.opacity(0.6)))
            Text(option.name)
              .font(.system(size: 14, weight: selected ? .semibold : .medium))
              .foregroundStyle(selected ? market.ink : market.muted)
          }.padding(.leading, 5).padding(.trailing, 12).frame(height: 41)
            .background {
              if selected {
                Capsule().fill(market.night ? Color.white.opacity(0.17) : Color.white)
                  .shadow(color: .black.opacity(0.09), radius: 4, y: 2)
                  .matchedGeometryEffect(id: "scene", in: selection)
              }
            }
        }.buttonStyle(Pressure())
          .accessibilityLabel("选择\(option.name)")
          .accessibilityAddTraits(selected ? .isSelected : [])
      }
    }
    .padding(4)
    .background(market.ink.opacity(0.07), in: Capsule())
  }

  private var bottom: some View {
    ZStack {
      HStack {
        HStack(spacing: 6) {
          LoafMark(size: 26)
          Text("今日售出")
          Text("\(model.todayLoaves) 个面包").fontWeight(.semibold).monospacedDigit()
        }.font(.system(size: 13, design: .rounded)).foregroundStyle(market.muted)
        Spacer()
        if model.page == .home {
          smallButton("试营业", model.developerMode ? "play.circle" : "lock") {
            model.requestTrial()
          }
          .help(model.developerMode ? "试看一单面包，不计入统计" : "了解如何开启试营业")
          if model.didFinish {
            smallButton("结束今天", "moon.stars") {
              model.didFinish = false
              model.closeWindow?()
            }
          }
        } else {
          Text("仅存于本机").font(.system(size: 13)).foregroundStyle(market.muted)
        }
      }
      HStack(spacing: 4) {
        navButton(.home, title: "主页", symbol: "house.fill")
        navButton(.stats, title: "统计", symbol: "chart.bar.fill")
      }
      .padding(5)
      .glassCapsule()
      .shadow(color: Color.black.opacity(market.night ? 0.15 : 0.055), radius: 10, y: 5)
    }
  }

  private func smallButton(_ text: String, _ symbol: String, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      Label(text, systemImage: symbol).font(.system(size: 14, weight: .medium))
        .foregroundStyle(market.muted).padding(.vertical, 10).padding(.leading, 14)
    }.buttonStyle(Pressure())
  }

  private func navButton(_ page: Model.Page, title: String, symbol: String) -> some View {
    let active = model.page == page
    return Button {
      withAnimation(reduced ? nil : .spring(duration: 0.35)) { model.page = page }
    } label: {
      Label(title, systemImage: symbol)
        .font(.system(size: 15, weight: active ? .semibold : .medium))
        .foregroundStyle(active ? market.accent : market.muted)
        .frame(width: 100, height: 40)
        .background {
          if active {
            Capsule().fill(market.accent.opacity(market.night ? 0.16 : 0.11))
              .matchedGeometryEffect(id: "navbar", in: nav)
          }
        }
    }.buttonStyle(Pressure()).accessibilityAddTraits(active ? .isSelected : [])
  }
}

struct StartCard: View {
  let mode: Mode
  @Binding var minutes: Int
  let start: () -> Void
  @EnvironmentObject private var model: Model
  private var showTime: Binding<Bool> {
    Binding(
      get: { model.editing == mode },
      set: { visible in
        if visible { model.editing = mode } else if model.editing == mode { model.editing = nil }
      })
  }
  @State private var hover = false
  @Environment(\.accessibilityReduceMotion) private var reduced
  private var ink: Color { Color(hex: mode == .focus ? 0x743D25 : 0x25584D) }
  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let unit = min(w, h)
      let radius = unit * 0.076
      ZStack(alignment: .topLeading) {
        Button(action: start) {
          ZStack(alignment: .top) {
            Picture.load(mode == .focus ? "StudyCard" : "RestCard")
              .resizable().interpolation(.high)
              .scaledToFill()
              .frame(width: w, height: h)
              .scaleEffect(hover && !reduced ? 1.016 : 1)
              .clipped()
            HStack {
              Text(mode.name).font(.system(size: unit * 0.067, weight: .bold, design: .rounded))
                .tracking(1.6)
              Spacer()
              Image(systemName: "play.fill")
                .font(.system(size: unit * 0.04, weight: .semibold))
                .padding(.leading, 2)
                .frame(width: unit * 0.108, height: unit * 0.108)
                .background(Color.white.opacity(hover ? 0.84 : 0.58), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.68), lineWidth: 1))
            }.padding(.horizontal, unit * 0.072).padding(.top, unit * 0.056)
          }.frame(width: w, height: h)
        }.buttonStyle(Pressure())
          .accessibilityLabel("开始\(mode.name)，\(minutes) 分钟")
          .help("开始\(mode.name)")
        Button {
          model.editing = mode
        } label: {
          HStack(spacing: unit * 0.03) {
            Text(Session.countdown(Double(minutes * 60)))
              .font(
                .system(
                  size: unit * (minutes < 100 ? 0.14 : 0.125), weight: .semibold, design: .rounded)
              )
              .monospacedDigit()
              .tracking(-1.9)
            Image(systemName: "slider.horizontal.3")
              .font(.system(size: unit * 0.036, weight: .medium))
              .frame(width: unit * 0.075, height: unit * 0.075)
              .background(Color.white.opacity(0.47), in: Circle())
          }
        }
        .buttonStyle(Pressure())
        .padding(.leading, unit * 0.069).padding(.top, unit * 0.155)
        .accessibilityLabel("调整\(mode.name)时长")
        .help("调整时长")
        .popover(isPresented: showTime, arrowEdge: .bottom) {
          TimerOptions(mode, minutes: $minutes)
        }
      }
      .foregroundStyle(ink)
      .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: radius, style: .continuous)
          .stroke(.white.opacity(0.56), lineWidth: 1.5).allowsHitTesting(false)
      )
      .shadow(color: ink.opacity(hover ? 0.16 : 0.09), radius: hover ? 18 : 13, y: hover ? 10 : 6)
      .offset(y: hover && !reduced ? -3 : 0)
      .animation(.easeInOut(duration: 0.28), value: hover)
      .onHover { hover = $0 }
    }
  }
}
