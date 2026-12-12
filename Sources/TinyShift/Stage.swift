import AppKit
import BakeryScene
import SpriteKit
import SwiftUI
import TinyShiftCore

/// Visibility affects rendering only. The timer and the scheduled alert outlive this view.
@MainActor final class ShopView: SKView {
  private var visibility: NSObjectProtocol?
  var frozen = false { didSet { if frozen != oldValue { refresh() } } }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if let visibility { NotificationCenter.default.removeObserver(visibility) }
    if let window {
      visibility = NotificationCenter.default.addObserver(
        forName: NSWindow.didChangeOcclusionStateNotification,
        object: window, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.refresh() }
      }
    }
    refresh()
  }
  private func refresh() {
    let occluded = window.map { !$0.occlusionState.contains(.visible) } ?? true
    isPaused = occluded || frozen
  }
  deinit {
    if let visibility { NotificationCenter.default.removeObserver(visibility) }
  }
}

struct SceneCanvas: NSViewRepresentable {
  let market: Market
  let plan: MarketPlan?
  var rate: Int
  var calm: Bool
  var freeze: Bool
  let clock: () -> TimeInterval

  func makeNSView(context: Context) -> ShopView {
    let view = ShopView(frame: .zero)
    view.allowsTransparency = false
    view.ignoresSiblingOrder = true
    view.shouldCullNonVisibleNodes = true
    let scene = MarketScene(market: market, plan: plan)
    scene.poseRate = Double(rate)
    scene.reducedMotion = calm
    scene.elapsedTime = clock
    scene.present(elapsed: clock())
    view.presentScene(scene)
    return view
  }

  func updateNSView(_ view: ShopView, context: Context) {
    guard let stage = view.scene as? MarketScene else { return }
    stage.elapsedTime = clock
    stage.poseRate = Double(rate)
    stage.reducedMotion = calm
    let preferred = calm ? 15 : 30
    if view.preferredFramesPerSecond != preferred { view.preferredFramesPerSecond = preferred }
    if freeze && !view.frozen {
      // Present the exact contact pose before drawing is suspended, even after a wake.
      stage.present(elapsed: clock())
      view.setNeedsDisplay(view.bounds)
    }
    view.frozen = freeze
  }

  static func dismantleNSView(_ view: ShopView, coordinator: ()) {
    (view.scene as? MarketScene)?.elapsedTime = nil
    view.presentScene(nil)
  }
}

/// The sign and serving counter remain in the visible area at either aspect ratio.
/// Extra-wide monitors get a soft perimeter instead of stretching the artwork.
struct FullBleed<Content: View>: View {
  let market: Market
  @ViewBuilder let scene: () -> Content
  var body: some View {
    GeometryReader { proxy in
      let ratio = 1585.0 / 992.0
      let width = proxy.size.width
      let height = proxy.size.height
      let stageWidth = max(width, height * ratio)
      let stageHeight = stageWidth / ratio
      let actual = min(stageWidth, height * 1.99)
      ZStack(alignment: .top) {
        if stageHeight > 1.25 * height {
          Picture.load(BakeryArt.backdrop(market)).resizable().scaledToFill()
            .frame(width: width, height: height).clipped().blur(radius: 50)
        }
        scene()
          .frame(width: actual, height: actual / ratio)
          .offset(x: max(0, stageWidth - width) * 0.18)
      }
      .frame(width: width, height: height, alignment: .top)
      .clipped()
    }
  }
}

struct RunningView: View {
  @EnvironmentObject var model: Model
  @Environment(\.accessibilityReduceMotion) private var reduce
  let session: Session
  let fullScreen: () -> Void

  var body: some View {
    let market = session.market
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let unit = min(w, h * 1.82)
      let box = unit * (market.night ? 0.266 : 0.285)
      let atX = w * (market.night ? 0.799 : 0.828)
      let atY = h * (market.night ? 0.382 : 0.366)
      ZStack {
        FullBleed(market: market) {
          SceneCanvas(
            market: market, plan: session.plan, rate: model.pace, calm: reduce || model.calm,
            freeze: session.paused || session.completed
          ) { [weak model = model] in
            model?.elapsed ?? session.credited
          }
        }
        if !market.night {
          RadialGradient(
            colors: [.black.opacity(0.36), .black.opacity(0.18), .clear],
            center: .center, startRadius: unit * 0.055, endRadius: unit * 0.252
          )
          .frame(width: unit * 0.54, height: unit * 0.54)
          .position(x: atX, y: atY).allowsHitTesting(false)
        }
        if session.completed {
          Button(action: { model.home() }) {
            Color.clear.contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel("返回主页")
          finishPanel(width: box)
            .position(x: atX, y: atY)
        } else {
          timer(width: box)
            .padding(.vertical, market.night ? unit * 0.027 : 0)
            .frame(width: box)
            .background {
              if market.night {
                Color.black.opacity(0.12).glassBox(radius: box * 0.13)
                  .clipShape(RoundedRectangle(cornerRadius: box * 0.13, style: .continuous))
              }
            }
            .position(x: atX, y: atY)
          VStack {
            HStack {
              Spacer()
              RoundAction(symbol: "arrow.up.left.and.arrow.down.right", title: "切换全屏", size: 33) {
                fullScreen()
              }
              .glassCapsule()
            }.padding(21)
            Spacer()
          }
        }
      }
      .foregroundStyle(.white)
      .environment(\.colorScheme, .dark)
    }
    .ignoresSafeArea()
    .alert("提前结束本次\(session.mode.name)？", isPresented: $model.confirmingStop) {
      Button("继续\(session.mode.name)", role: .cancel) { model.cancelStop() }
      Button("结束", role: .destructive) { model.endEarly() }
    } message: {
      Text(session.mode == .focus ? "已经学习的时间会保留，本轮不计入完成次数。" : "结束后回到主页，可以再选一次学习或休息。")
    }
  }

  private func timer(width: CGFloat) -> some View {
    let night = session.market.night
    let artWidth = width * (night ? 0.815 : 0.80)
    let fraction = 1 - Double(model.secondsLeft) / session.duration
    return VStack(spacing: width * 0.043) {
      if session.paused || session.mode == .rest {
        Text(session.paused ? "已暂停" : "休息中")
          .font(.system(size: max(14, width * 0.052), weight: .semibold)).tracking(2)
          .shadow(radius: 3, y: 1)
      }
      Text(Session.countdown(Double(model.secondsLeft)))
        .monospacedDigit()
        .font(.system(size: width * (night ? 0.239 : 0.263), weight: .semibold, design: .rounded))
        .lineLimit(1).minimumScaleFactor(0.62)
        .shadow(color: .black.opacity(0.21), radius: 6, y: 2)
        .frame(width: width * (night ? 0.88 : 0.98))
        .accessibilityLabel("剩余 \(model.secondsLeft) 秒")
      Capsule().fill(.white.opacity(0.28))
        .frame(width: artWidth, height: max(6, width * 0.027))
        .overlay(alignment: .leading) {
          if fraction > 0 {
            Capsule().fill(.white)
              .frame(width: max(4, artWidth * fraction))
              .animation(.linear(duration: 0.22), value: fraction)
          }
        }.shadow(color: .black.opacity(0.20), radius: 4)
      if let plan = session.plan {
        Label("\(model.sold) / \(plan.total)", systemImage: "basket")
          .font(.system(size: width * 0.074, weight: .medium, design: .rounded))
          .monospacedDigit()
          .shadow(color: .black.opacity(0.38), radius: 4, y: 1)
          .accessibilityLabel("已售 \(model.sold) 个面包，共 \(plan.total) 个")
      }
      HStack(spacing: width * 0.035) {
        RoundAction(
          symbol: session.paused ? "play.fill" : "pause.fill",
          title: session.paused ? "继续（空格）" : "暂停（空格）",
          size: max(37, width * 0.148)
        ) { model.togglePause() }
        .keyboardShortcut(.space, modifiers: [])
        RoundAction(symbol: "stop.fill", title: "提前结束", size: max(37, width * 0.148)) {
          model.askToStop()
        }
      }
      .padding(.vertical, 4).padding(.horizontal, 9).glassCapsule()
      .padding(.top, width * 0.027)
    }
  }

  private func finishPanel(width: CGFloat) -> some View {
    Button {
      model.home()
    } label: {
      VStack(spacing: width * 0.046) {
        Image(systemName: session.mode == .focus ? "checkmark.seal.fill" : "cup.and.saucer.fill")
          .font(.system(size: width * 0.11, weight: .medium))
          .foregroundStyle(Color(hex: 0xFFDA8C))
        Text(session.mode.finishedName)
          .font(.system(size: width * 0.092, weight: .bold, design: .rounded))
        HStack(spacing: width * 0.047) {
          Text("00:00")
          if let plan = session.plan {
            Label("\(model.sold) / \(plan.total)", systemImage: "basket")
              .accessibilityLabel("售出全部 \(plan.total) 个面包")
          } else {
            Text("休息好了")
          }
        }
        .font(.system(size: max(13, width * 0.061), weight: .medium, design: .rounded))
        .monospacedDigit()
        Label("返回主页", systemImage: "arrow.turn.up.left")
          .font(.system(size: max(13, width * 0.048), weight: .semibold))
          .padding(.horizontal, 16).padding(.vertical, 10)
          .background(.white.opacity(0.17), in: Capsule()).padding(.top, 5)
      }.frame(width: width).padding(.vertical, width * 0.09).glassBox(radius: width * 0.124)
    }.buttonStyle(Pressure()).keyboardShortcut(.return, modifiers: [])
  }
}

struct TrialView: View {
  @EnvironmentObject var model: Model
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var start = Date()
  @State private var last = false
  @State private var paused: Date?
  private static let plan: MarketPlan = {
    for seed in 0...1024 {
      let p = MarketPlan(minutes: 40, seed: UInt64(seed))
      if p.orders[0].guest == .bear && p.orders[0].items == [.croissant]
        && p.orders.last?.guest == .hedgehog
      {
        return p
      }
    }
    return MarketPlan(minutes: 40, seed: 71)
  }()

  var body: some View {
    let end = last ? Self.plan.duration : Self.plan.orders[0].delivery
    let counter = { [start, paused, last] in
      end - 11.8 + min(last ? 11.8 : 14.8, (paused ?? Date()).timeIntervalSince(start))
    }
    ZStack(alignment: .bottom) {
      FullBleed(market: model.market) {
        SceneCanvas(
          market: model.market, plan: Self.plan, rate: model.pace, calm: model.calm || reduced,
          freeze: paused != nil, clock: counter)
      }
      .id(start)
      .ignoresSafeArea()
      VStack(alignment: .trailing, spacing: 12) {
        HStack {
          Text("试营业").font(.headline)
          Spacer()
          RoundAction(symbol: "xmark", title: "回到主页", size: 29, filled: true) {
            model.preview = false
          }
          .keyboardShortcut(.escape, modifiers: [])
        }
        Picker("订单", selection: $last) {
          Text("第一单").tag(false)
          Text("最后一单").tag(true)
        }.labelsHidden().pickerStyle(.segmented)
          .onChange(of: last) { _, _ in replay() }
        Picker("夹取节奏", selection: $model.pace) {
          ForEach([4, 8, 12], id: \.self) { Text("\($0) 帧").tag($0) }
        }.labelsHidden().pickerStyle(.segmented)
          .onChange(of: model.pace) { _, _ in replay() }
        TimelineView(.periodic(from: .now, by: 0.15)) { _ in
          let finished = counter() >= end + (last ? 0 : 3) - 0.001
          HStack {
            Text("不计入统计").font(.caption).foregroundStyle(.secondary)
            Spacer()
            if !finished {
              RoundAction(
                symbol: paused == nil ? "pause.fill" : "play.fill",
                title: paused == nil ? "暂停" : "继续", size: 33
              ) {
                if let paused {
                  start += Date().timeIntervalSince(paused)
                  self.paused = nil
                } else {
                  paused = Date()
                }
              }
            }
            RoundAction(symbol: "arrow.clockwise", title: "重播", size: 33, filled: true) { replay() }
          }
        }
      }
      .frame(width: 221).padding(18).glassBox(radius: 26)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
      .padding(.trailing, 38)
    }.ignoresSafeArea()
  }

  private func replay() {
    paused = nil
    start = Date()
  }
}
