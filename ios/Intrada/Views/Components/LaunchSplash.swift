import SwiftUI

/// One moment of the first-launch splash (#2277): the five staff lines are
/// strings, plucked bottom to top, then strummed as the icon comes in. The
/// wordmark appears and swipes, the group rises to the welcome's title, and the
/// staff and icon clear as the welcome builds.
struct SplashFrame {
  struct Item {
    var opacity: Double
    var offset: CGFloat
  }

  /// A string pulled `amount` points at `at`, on the 390 point design canvas.
  struct Bend {
    var amount: CGFloat
    var at: CGFloat

    func offset(at x: CGFloat) -> CGFloat {
      amount * (x < at ? (x + 4) / (at + 4) : (396 - x) / (396 - at))
    }
  }

  /// The highlighter dot under a finger about to pluck `line`.
  struct Dot {
    var line: Int
    var x: CGFloat
    var opacity: Double
    var pull: CGFloat
  }

  var staff: [CGFloat]
  var iconScale: CGFloat
  var iconOpacity: Double
  var keyFill: Double
  var keyDip: CGFloat
  var wordOpacity: Double
  var wordRise: CGFloat
  var swipe: CGFloat
  var splashOpacity: Double
  var splashLift: CGFloat
  /// 0 with the wordmark under the icon in the middle, 1 with it at the welcome's title.
  var wordTravel: CGFloat
  /// Tagline, the three pillars, Skip, then the button.
  var items: [Item]
  /// The returning splash's paper, which fades to show the app beneath.
  var paperOpacity: Double = 1
  /// Per staff line, top to bottom, every bend it is ringing with.
  var bends: [[Bend]] = []
  var dots: [Dot] = []

  static let strumCue = 1.95
  static let pluckCues: [Double] = (0..<5).map { 0.6 + Double($0) * 0.22 }
  static let hapticCues = pluckCues + [strumCue]
  static let itemsCue = 3.35
  static let itemStagger = 0.06
  static let itemDuration = 0.35
  static let itemCount = 6
  static let duration = itemsCue + Double(itemCount - 1) * itemStagger + itemDuration

  static func at(_ t: Double) -> SplashFrame {
    let strum = strumCue
    let dip =
      t > strum - 0.03 && t < strum + 0.3 ? sin(.pi * progress(t, strum - 0.03, strum + 0.3)) : 0
    let out = tween(t, itemsCue, itemsCue + 0.45, Ease.enter)
    let word = tween(t, 2.35, 2.85, Ease.enter)
    return SplashFrame(
      staff: (0..<5).map { i in
        let delay = Double(4 - i) * 0.06
        return CGFloat(tween(t, -0.25 + delay, 0.45 + delay, Ease.enter))
      },
      iconScale: lerp(0.94, 1, tween(t, strum - 0.25, strum + 0.1, Ease.enter))
        * CGFloat(1 - 0.018 * dip),
      iconOpacity: tween(t, strum - 0.25, strum - 0.03, Ease.enter),
      keyFill: t < strum + 0.06
        ? tween(t, strum - 0.05, strum + 0.06, Ease.enter)
        : 1 - tween(t, strum + 0.45, strum + 1.3, Ease.draw),
      keyDip: CGFloat(dip * 0.5),
      wordOpacity: word,
      wordRise: lerp(8, 0, tween(t, 2.35, 2.9, Ease.enter)),
      swipe: CGFloat(tween(t, 2.9, 3.35, Ease.draw)),
      splashOpacity: 1 - out,
      splashLift: 0,
      wordTravel: CGFloat(tween(t, 2.3, 3.3, Ease.draw)),
      items: (0..<itemCount).map { n in
        let start = itemsCue + Double(n) * itemStagger
        let p = tween(t, start, start + itemDuration, Ease.enter)
        return Item(opacity: p, offset: lerp(6, 0, p))
      },
      bends: (0..<5).map { i in
        guard t < 3.85 else { return [] }
        let n = 4 - i
        return [
          ring(
            t, at: pluckCues[n], amplitude: 6, pull: 0.18, decay: 3.2,
            point: 90 + 35 * CGFloat(n)),
          ring(
            t, at: strum - 0.06 + Double(i) * 0.03, amplitude: 3.5, pull: 0.12, decay: 3.2,
            point: 300),
        ]
      },
      dots: (0..<5).map { n in
        let cue = pluckCues[n]
        let lead = tween(t, cue - 0.18, cue - 0.04, Ease.enter)
        let fade = tween(t - cue, 0, 0.3, Ease.enter)
        return Dot(
          line: 4 - n, x: 90 + 35 * CGFloat(n), opacity: lead * (1 - fade),
          pull: t < cue ? 6 * CGFloat(tween(t, cue - 0.18, cue, Ease.draw)) : 0)
      })
  }

  /// A string pulled up to its pluck point, let go, then ringing and dying away.
  private static func ring(
    _ t: Double, at cue: Double, amplitude: Double, pull: Double, decay: Double, point: CGFloat
  ) -> Bend {
    let amount: Double
    if t < cue - pull {
      amount = 0
    } else if t < cue {
      amount = -amplitude * tween(t, cue - pull, cue, Ease.draw)
    } else {
      let tau = t - cue
      amount = -amplitude * exp(-decay * tau) * cos(2 * .pi * 4.5 * tau)
    }
    return Bend(amount: CGFloat(amount), at: point)
  }

  private static func progress(_ t: Double, _ start: Double, _ end: Double) -> Double {
    min(max((t - start) / (end - start), 0), 1)
  }

  private static func tween(
    _ t: Double, _ start: Double, _ end: Double, _ ease: (Double) -> Double
  ) -> Double {
    ease(progress(t, start, end))
  }

  private static func lerp(_ from: CGFloat, _ to: CGFloat, _ p: Double) -> CGFloat {
    from + (to - from) * CGFloat(p)
  }

  private enum Ease {
    static func enter(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func draw(_ x: Double) -> Double {
      x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }
  }

  @MainActor
  static func playHaptics(_ cues: [Double], since start: Date) async {
    for cue in cues {
      let wait = start.addingTimeInterval(cue).timeIntervalSinceNow
      if wait > 0 {
        guard (try? await Task.sleep(for: .seconds(wait))) != nil else { return }
      }
      Haptic.impact.play()
    }
  }
}

// ── Returning launch (#2278) ──

extension SplashFrame {
  /// The film's 1.5 second launch, stretched by a third.
  private static let stretch = 4.0 / 3.0
  static let returningStrumCue = 0.55 * stretch

  static func returningDuration(reduceMotion: Bool) -> Double {
    reduceMotion ? IntradaMotion.reduceFade : 2.0
  }

  /// Under Reduce Motion only the paper fades, and nothing moves.
  static func returning(at t: Double, reduceMotion: Bool) -> SplashFrame {
    guard !reduceMotion else {
      return SplashFrame(
        staff: Array(repeating: 0, count: 5), iconScale: 1, iconOpacity: 0, keyFill: 1,
        keyDip: 0, wordOpacity: 0, wordRise: 0, swipe: 1, splashOpacity: 0, splashLift: 0,
        wordTravel: 0, items: [],
        paperOpacity: 1 - tween(t, 0, IntradaMotion.reduceFade, Ease.enter))
    }
    let f = t / stretch
    let strum = 0.55
    let dip =
      f > strum - 0.03 && f < strum + 0.25 ? sin(.pi * progress(f, strum - 0.03, strum + 0.25)) : 0
    let out = tween(t, 1.5, 1.8, Ease.enter)
    return SplashFrame(
      staff: (0..<5).map { i in
        let delay = Double(4 - i) * 0.03
        return CGFloat(tween(f, -0.15 + delay, 0.4 + delay, Ease.enter))
      },
      iconScale: lerp(0.95, 1, tween(f, strum - 0.2, strum + 0.1, Ease.enter))
        * CGFloat(1 - 0.015 * dip),
      iconOpacity: tween(f, strum - 0.2, strum, Ease.enter),
      keyFill: f < strum + 0.05
        ? tween(f, strum - 0.05, strum + 0.05, Ease.enter)
        : 1 - tween(f, strum + 0.2, strum + 0.7, Ease.draw),
      keyDip: CGFloat(dip * 0.5),
      wordOpacity: tween(f, 0.45, 0.85, Ease.enter),
      wordRise: lerp(6, 0, tween(f, 0.45, 0.9, Ease.enter)),
      swipe: CGFloat(tween(f, 0.75, 1.1, Ease.draw)),
      splashOpacity: 1 - out,
      splashLift: lerp(0, -12, out),
      wordTravel: 0,
      items: [],
      paperOpacity: 1 - tween(t, 1.65, 2.0, Ease.enter),
      bends: (0..<5).map { i in
        guard f < 1.45 else { return [] }
        return [
          ring(
            f, at: strum - 0.05 + Double(i) * 0.025, amplitude: 3, pull: 0.1, decay: 4.5,
            point: 300)
        ]
      })
  }
}

/// Plays once over the app on a returning cold launch, and a tap skips it.
struct ReturningSplash: View {
  enum Phase { case deciding, playing, done }

  /// The welcome has its own splash, and a session to reopen never waits on
  /// one. The core only knows the welcome is due once the library and history
  /// have loaded, so a fresh install waits for them (#2278).
  static func decide(for store: Store) async -> Phase {
    guard store.recoverableSession == nil else { return .done }
    await store.settle()
    return store.viewModel?.firstRun.showsWelcome == false ? .playing : .done
  }

  let onFinish: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date.now

  var body: some View {
    TimelineView(.animation) { context in
      ReturningSplashLayer(
        frame: .returning(at: context.date.timeIntervalSince(start), reduceMotion: reduceMotion))
    }
    .contentShape(Rectangle())
    .onTapGesture(perform: onFinish)
    .task {
      guard !reduceMotion else { return }
      await SplashFrame.playHaptics([SplashFrame.returningStrumCue], since: start)
    }
    .task {
      let duration = SplashFrame.returningDuration(reduceMotion: reduceMotion)
      guard (try? await Task.sleep(for: .seconds(duration))) != nil else { return }
      onFinish()
    }
  }
}

struct ReturningSplashLayer: View {
  let frame: SplashFrame

  var body: some View {
    ZStack {
      PaperBackground().opacity(frame.paperOpacity)
      LaunchSplashLayer(frame: frame)
      GeometryReader { geo in
        Wordmark(swipe: frame.swipe)
          .frame(width: geo.size.width)
          .offset(
            y: LaunchSplashLayer.wordTop(in: geo.size.height) + frame.wordRise + frame.splashLift
          )
          .opacity(frame.wordOpacity * frame.splashOpacity)
      }
    }
    .accessibilityHidden(true)
  }
}

/// The app's name in the highlighter, as both splashes and the welcome draw it.
struct Wordmark: View {
  let swipe: CGFloat

  var body: some View {
    Text("Intrada")
      .font(IntradaFont.pageTitle)
      .foregroundStyle(IntradaColor.ink)
      .markerSwipe(progress: swipe)
  }
}

/// The staff and icon of both splashes. Each draws its own wordmark: on first
/// launch it is the welcome's title, moved by the same frame.
struct LaunchSplashLayer: View {
  let frame: SplashFrame
  /// How far the group has risen from the middle towards the welcome's title.
  var rise: CGFloat = 0
  @Environment(\.marker) private var marker

  /// The icon sits this far above the middle, and the wordmark's top this far
  /// below the icon's centre, as on the 390 by 844 design canvas.
  private static let centreLift: CGFloat = 42
  private static let wordGap: CGFloat = 82

  static func iconCentre(in height: CGFloat) -> CGFloat { height / 2 - centreLift }
  static func wordTop(in height: CGFloat) -> CGFloat { iconCentre(in: height) + wordGap }

  private static let lineSpacing: CGFloat = 9
  private static let lineWidth: CGFloat = 1.5
  private static let canvasWidth: CGFloat = 390
  private static let dotRadius: CGFloat = 4.2

  var body: some View {
    GeometryReader { geo in
      let centreY = Self.iconCentre(in: geo.size.height)
      let scale = geo.size.width / Self.canvasWidth
      ZStack {
        ForEach(frame.staff.indices, id: \.self) { i in
          string(i, y: centreY + (CGFloat(i) - 2) * Self.lineSpacing, scale: scale)
            .trim(from: 0, to: frame.staff[i])
            .stroke(
              IntradaColor.divider,
              style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
        }
        ForEach(frame.dots.indices, id: \.self) { n in
          let dot = frame.dots[n]
          Circle()
            .fill(marker)
            .frame(width: Self.dotRadius * 2, height: Self.dotRadius * 2)
            .opacity(dot.opacity)
            .position(
              x: dot.x * scale,
              y: centreY + (CGFloat(dot.line) - 2) * Self.lineSpacing - dot.pull)
        }
        AppIconTile(keyFill: frame.keyFill, keyDip: frame.keyDip)
          .scaleEffect(frame.iconScale)
          .opacity(frame.iconOpacity)
          .position(x: geo.size.width / 2, y: centreY)
      }
      .opacity(frame.splashOpacity)
      .offset(y: frame.splashLift - rise)
    }
    .accessibilityHidden(true)
  }

  /// One staff line, bent by whatever it is ringing with.
  private func string(_ line: Int, y: CGFloat, scale: CGFloat) -> Path {
    let bends = line < frame.bends.count ? frame.bends[line] : []
    var path = Path()
    var x: CGFloat = -4
    while x < 396 {
      let point = CGPoint(
        x: x * scale, y: y + bends.reduce(0) { $0 + $1.offset(at: x) })
      if x == -4 { path.move(to: point) } else { path.addLine(to: point) }
      x += 6
    }
    path.addLine(to: CGPoint(x: 396 * scale, y: y))
    return path
  }
}

/// The app icon's art: a piano keyboard on a highlighter tile, one key of it
/// optionally pressed in the highlighter.
struct AppIconTile: View {
  let keyFill: Double
  let keyDip: CGFloat
  @Environment(\.marker) private var marker

  static let size: CGFloat = 92

  var body: some View {
    let tile = RoundedRectangle(cornerRadius: Self.size * 0.225, style: .continuous)
    tile.fill(marker)
      .overlay(tile.strokeBorder(IntradaColor.iconInk.opacity(IntradaOpacity.wash), lineWidth: 1))
      .overlay(
        keyboard
          .frame(width: Self.size * 0.6, height: Self.size * 0.6)
      )
      .frame(width: Self.size, height: Self.size)
      .dropShadow(.appIcon)
  }

  /// Drawn on the icon's 24-unit grid.
  private var keyboard: some View {
    Canvas { context, size in
      context.scaleBy(x: size.width / 24, y: size.height / 24)
      let ink = GraphicsContext.Shading.color(IntradaColor.iconInk)
      let line = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
      let body = Path(roundedRect: CGRect(x: 2.5, y: 6, width: 19, height: 12), cornerRadius: 1.5)
      context.fill(body, with: .color(IntradaColor.paperTop))
      context.stroke(body, with: ink, style: line)
      context.fill(
        Path(CGRect(x: 12.6, y: 12.4 + keyDip, width: 3.6, height: 5.2 - keyDip)),
        with: .color(marker.opacity(keyFill)))
      var gaps = Path()
      for x in [7.25, 12, 16.75] {
        gaps.move(to: CGPoint(x: x, y: 12))
        gaps.addLine(to: CGPoint(x: x, y: 18))
      }
      context.stroke(gaps, with: ink, style: line)
      for x in [5.85, 10.6, 15.35] {
        context.fill(
          Path(roundedRect: CGRect(x: x, y: 6, width: 2.8, height: 6), cornerRadius: 0.4),
          with: ink)
      }
    }
  }
}

extension View {
  /// A welcome item held hidden by the splash until its turn; nil is at rest.
  func splashItem(_ frame: SplashFrame?, _ index: Int) -> some View {
    opacity(frame?.items[index].opacity ?? 1)
      .offset(y: frame?.items[index].offset ?? 0)
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      LaunchSplashLayer(frame: .at(2.8))
    }
  }

  #Preview("Returning") {
    ReturningSplashLayer(frame: .returning(at: 0.4, reduceMotion: false))
  }
#endif
