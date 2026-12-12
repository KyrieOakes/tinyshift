import AppKit
import BakeryScene
import SpriteKit
import SwiftUI
import TinyShiftCore

/// Visibility affects rendering only. The timer and the scheduled alert outlive this view.
@MainActor final class ShopView: SKView {
  private var visibility: NSObjectProtocol?
  private var settle: Task<Void, Never>?
  var lastStill: Double? { didSet { if lastStill != oldValue { refresh() } } }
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
    settle?.cancel()
    isPaused = occluded
    guard !occluded, lastStill != nil else { return }
    // SKView won't composite a new drawable while isPaused is true, even if
    // setNeedsDisplay is requested. Wake briefly on every seek, with the clock
    // fixed to the requested instant, then stop submitting frames altogether.
    settle = Task { [weak self] in
      do {
        try await Task.sleep(
          for: .milliseconds(
            self?.preferredFramesPerSecond == PlaybackRate.economy.rawValue ? 350 : 190))
      } catch { return }
      self?.isPaused = true
    }
  }
  deinit {
    settle?.cancel()
    if let visibility { NotificationCenter.default.removeObserver(visibility) }
  }
}

struct SceneCanvas: NSViewRepresentable {
  let market: Market
  let plan: MarketPlan?
  var rate: PlaybackRate
  var calm: Bool
  var freeze: Bool
  var trial: TrialClip? = nil
  let clock: () -> TimeInterval

  func makeNSView(context: Context) -> ShopView {
    let view = ShopView(frame: .zero)
    view.allowsTransparency = false
    view.ignoresSiblingOrder = true
    view.shouldCullNonVisibleNodes = true
    let scene = MarketScene(market: market, plan: plan, trial: trial)
    scene.playback = rate
    view.preferredFramesPerSecond = rate.rawValue
    scene.reducedMotion = calm
    scene.elapsedTime = clock
    scene.present(elapsed: clock())
    view.presentScene(scene)
    return view
  }

  func updateNSView(_ view: ShopView, context: Context) {
    guard let stage = view.scene as? MarketScene else { return }
    if trial == nil, let plan { stage.restock(plan) }
    stage.elapsedTime = clock
    let changed = stage.playback != rate || stage.reducedMotion != calm
    stage.playback = rate
    stage.reducedMotion = calm
    let preferred = rate.rawValue
    if view.preferredFramesPerSecond != preferred { view.preferredFramesPerSecond = preferred }
    let target = freeze ? clock() : nil
    if let target, changed || view.lastStill != target {
      if changed { view.lastStill = nil }
      // Present the exact contact pose before drawing is suspended, even after a wake.
      stage.present(elapsed: target)
      view.setNeedsDisplay(view.bounds)
    }
    view.lastStill = target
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
            market: market, plan: model.shopPlan, rate: model.pace, calm: reduce || model.calm,
            freeze: session.paused || session.ended != nil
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
        if session.reachedTarget {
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
        }
        if model.completionBanner == nil && session.ended == nil {
          VStack {
            HStack {
              Spacer()
              SoundButton(size: 33, filled: false).glassCapsule()
              RoundAction(symbol: "arrow.up.left.and.arrow.down.right", title: "切换全屏", size: 33) {
                fullScreen()
              }
              .glassCapsule()
            }.padding(21)
            Spacer()
          }
        }
      }
      .overlay(alignment: .topTrailing) {
        ZStack {
          if model.completionBanner == session.id {
            completionBanner
              .transition(.move(edge: .top).combined(with: .opacity))
              .task {
                do { try await Task.sleep(for: .seconds(7)) } catch { return }
                if model.completionBanner == session.id { model.completionBanner = nil }
              }
          }
        }
        .padding(.top, 16).padding(.trailing, 20)
        .animation(
          reduce || model.calm ? nil : .easeOut(duration: 0.24), value: model.completionBanner)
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

  private var completionBanner: some View {
    Button {
      model.completionBanner = nil
    } label: {
      HStack(spacing: 12) {
        if session.mode == .focus {
          LoafMark(size: 44)
        } else {
          Image(systemName: "cup.and.saucer.fill").font(.system(size: 26))
            .foregroundStyle(Color(hex: 0xFFDA8C)).frame(width: 44)
            .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: 3) {
          Text(session.mode == .focus ? "学习目标达成" : "休息结束啦")
            .font(.system(size: 15, weight: .semibold, design: .rounded))
          Text(session.mode == .focus ? "点「确定」时结算" : "点「确定」回到主页")
            .font(.system(size: 12)).opacity(0.93)
        }
        Spacer()
        Image(systemName: "xmark").font(.system(size: 11, weight: .medium))
          .opacity(0.8).accessibilityHidden(true)
      }
      .padding(.horizontal, 15)
      .frame(width: 248, height: 64)
      .background(.black.opacity(0.23), in: RoundedRectangle(cornerRadius: 18))
      .glassBox(radius: 18)
    }.buttonStyle(Pressure()).help("收起提醒").accessibilityHint("收起提醒，保留当前画面")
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
    let radius = width * 0.124
    return VStack(spacing: width * 0.043) {
      HStack(spacing: width * 0.031) {
        Image(systemName: session.mode == .focus ? "checkmark.seal.fill" : "cup.and.saucer.fill")
          .foregroundStyle(Color(hex: 0xFFDA8C)).accessibilityHidden(true)
        Text(session.mode.finishedName)
      }
      .font(.system(size: width * 0.083, weight: .bold, design: .rounded))
      if session.isOvertime {
        HStack(spacing: width * 0.034) {
          Text(session.paused ? "已暂停" : "继续计时")
            .font(.system(size: max(13, width * 0.056), weight: .medium))
          Text("+" + Session.countdown(Double(model.extraSeconds)))
            .font(.system(size: width * 0.115, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .accessibilityLabel("已延长 \(model.extraSeconds) 秒")
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        Label("已售 \(model.sold) 个面包", systemImage: "basket")
          .font(.system(size: max(13, width * 0.06), weight: .medium, design: .rounded))
          .monospacedDigit()
      } else {
        Text("00:00").font(.system(size: width * 0.143, weight: .semibold, design: .rounded))
      }
      HStack(spacing: width * 0.04) {
        if session.isOvertime {
          RoundAction(
            symbol: session.paused ? "play.fill" : "pause.fill",
            title: session.paused ? "继续计时（空格）" : "暂停计时（空格）",
            size: max(36, width * 0.146), filled: true
          ) { model.togglePause() }
          .keyboardShortcut(.space, modifiers: [])
        }
        Button {
          model.confirmCompletion()
        } label: {
          Text("确定")
            .font(.system(size: max(14, width * 0.058), weight: .semibold))
            .foregroundStyle(Color(hex: 0x553016))
            .frame(width: width * 0.41, height: max(36, width * 0.146))
            .background(Color(hex: 0xFFE3A8), in: Capsule())
        }
        .buttonStyle(Pressure()).keyboardShortcut(.return, modifiers: [])
        .help(session.isOvertime ? "按当前学习时长结算并返回主页" : "返回主页")
      }.padding(.top, width * 0.012)
    }
    .frame(width: width * 0.9).padding(.horizontal, width * 0.05)
    .padding(.vertical, width * 0.081)
    .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: radius))
    .glassBox(radius: radius)
  }
}
