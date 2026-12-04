#if DEBUG
  import IntradaCoreFFI
  import SharedTypes
  import SwiftUI

  // ── #1627 sketch, option C: a content-sized start button and a settings ring ──

  struct ClickControlSketch: View {
    let metre: Metre
    let sounding: UInt16
    let currentBeat: Int?
    let bpm: Int
    var marking: String?
    var isRunning = false
    var unavailable = false
    var dotSize = IntradaSpacing.controlGap
    /// Ring fixed at the trailing edge, the pill growing towards the leading side.
    var ringPinned = false
    var onTempo: (Int) -> Void = { _ in }

    @Environment(\.marker) private var marker
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var dividerHeight: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 28

    private enum Fit { case full, compact, bare, grouped }

    var body: some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        pill
        settingsRing
      }
      .frame(maxWidth: .infinity, alignment: ringPinned ? .trailing : .center)
      .animation(reduceMotion ? nil : IntradaMotion.snappy, value: isRunning)
      .animation(reduceMotion ? nil : IntradaMotion.snappy, value: bpm)
    }

    // ── Start button ──

    var pill: some View {
      DragValue(
        value: bpm, step: 2, range: 40...208, tap: .action({}),
        accessibilityLabel: isRunning ? "Stop the metronome" : "Start the metronome",
        accessibilityValue: "", accessibilityIdentifier: "click.toggle", onChange: onTempo
      ) { shown, _ in
        ViewThatFits(in: .horizontal) {
          content(.full, shown)
          content(.compact, shown)
          content(isRunning ? .grouped : .bare, shown)
          content(isRunning ? .grouped : .bare, shown, squeezed: true)
        }
        .frame(minWidth: 0)
      }
      .disabled(unavailable)
      .background(isRunning ? marker : IntradaColor.surfaceSunken, in: Capsule())
      .overlay {
        Capsule().strokeBorder(
          isRunning ? Color.clear : IntradaColor.divider, lineWidth: 1)
      }
    }

    private func content(_ fit: Fit, _ shown: Int, squeezed squeezable: Bool = false)
      -> some View
    {
      return HStack(spacing: IntradaSpacing.cardCompact) {
        Circle()
          .fill(
            unavailable
              ? IntradaColor.danger : (isRunning ? IntradaColor.onMarker : IntradaColor.ink)
          )
          .frame(width: disc, height: disc)
          .overlay {
            Image(systemName: isRunning ? "stop.fill" : "play.fill")
              .iconSize(.caption)
              .foregroundStyle(isRunning ? marker : IntradaColor.onAccent)
          }
        if !unavailable {
          if isRunning {
            dots(fit)
          } else if fit != .bare {
            Text(TempoUnit.metreLabel(metre))
              .font(IntradaFont.label)
              .monospacedDigit()
              .foregroundStyle(IntradaColor.inkSecondary)
              .lineLimit(1)
              .fixedSize()
          }
          if fit == .full {
            HairlineDivider(axis: .vertical, colour: IntradaColor.divider)
              .frame(height: dividerHeight)
          }
        }
        Text(tempoText(shown))
          .font(IntradaFont.bodyMedium)
          .monospacedDigit()
          .foregroundStyle(unavailable ? IntradaColor.danger : IntradaColor.ink)
          .lineLimit(1)
          .minimumScaleFactor(squeezable ? 0.6 : 1)
          .fixedSize(horizontal: !squeezable, vertical: false)
      }
    }

    private func tempoText(_ shown: Int) -> String {
      if unavailable { return "Metronome unavailable" }
      if isRunning { return clickTempoWords(bpm: UInt16(shown), unit: metre.unit).text }
      return marking ?? "Metronome"
    }

    // ── Beat dots ──

    private func dots(_ fit: Fit) -> some View {
      let ranges = groupRanges
      let roomy = fit == .full
      return HStack(spacing: IntradaSpacing.controlGap) {
        ForEach(ranges.indices, id: \.self) { g in
          if fit == .grouped {
            SketchDot(
              size: dotSize, sounding: ranges[g].contains(where: sounds),
              current: currentBeat.map(ranges[g].contains) ?? false)
          } else {
            HStack(spacing: roomy ? IntradaSpacing.small : IntradaSpacing.xSmall) {
              ForEach(ranges[g], id: \.self) { beat in
                SketchDot(size: dotSize, sounding: sounds(beat), current: beat == currentBeat)
              }
            }
          }
        }
      }
    }

    private var groupRanges: [Range<Int>] {
      let groups = metre.groups.map { $0.map(Int.init) } ?? [Int(metre.beats)]
      var start = 0
      return groups.map { group in
        defer { start += group }
        return start..<(start + group)
      }
    }

    private func sounds(_ beat: Int) -> Bool { sounding & (1 << UInt16(beat)) != 0 }

    // ── Settings ring ──

    private var settingsRing: some View {
      Button {
      } label: {
        Image(systemName: "slider.horizontal.3")
          .iconSize(.inline)
          .foregroundStyle(unavailable ? IntradaColor.inkFainter : IntradaColor.ink)
          .frame(width: 44, height: 44)
          .overlay { Circle().strokeBorder(IntradaColor.divider, lineWidth: 1) }
      }
      .buttonStyle(PressRebound())
      .layoutPriority(1)
      .accessibilityLabel("Metronome settings")
    }
  }

  /// The bar line's beat dot at a chosen size: filled where the click sounds,
  /// hollow where it does not, a ring on the beat being heard.
  private struct SketchDot: View {
    let size: CGFloat
    let sounding: Bool
    let current: Bool
    @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1

    private var diameter: CGFloat { size * min(scale, 1.4) }

    var body: some View {
      Circle()
        .fill(sounding ? IntradaColor.accent : Color.clear)
        .frame(width: diameter, height: diameter)
        .overlay(
          Circle().strokeBorder(sounding ? Color.clear : IntradaColor.divider, lineWidth: 1.5)
        )
        .overlay(
          Circle().strokeBorder(IntradaColor.ink, lineWidth: 1.5).padding(-3)
            .opacity(current ? 1 : 0)
        )
    }
  }

  // ── Fixtures and previews ──

  @MainActor enum ClickControlSketchStates {
    static let common = Metre(beats: 4, unit: 4, groups: nil)
    static let long = Metre(beats: 12, unit: 8, groups: [3, 3, 3, 3])

    static let metres: [(name: String, metre: Metre, marking: String, ring: Int)] = [
      ("4/4", common, "Andante, 66", 1),
      ("5/4", Metre(beats: 5, unit: 4, groups: [3, 2]), "Andante, 66", 3),
      ("6/8", Metre(beats: 6, unit: 8, groups: [3, 3]), "Andante, 66", 3),
      ("7/8", Metre(beats: 7, unit: 8, groups: [3, 2, 2]), "Andante, 66", 3),
      ("8/8", Metre(beats: 8, unit: 8, groups: [3, 3, 2]), "Andante, 66", 3),
      ("9/8", Metre(beats: 9, unit: 8, groups: [3, 3, 3]), "Andante, 66", 4),
      ("12/8", long, "Allegro moderato, 120", 4),
    ]

    /// Filled and hollow beats both shown.
    static func mask(_ beats: Int) -> UInt16 { ((1 << UInt16(beats)) - 1) & ~0b100 & ~0b100000 }

    static var stopped: some View {
      page {
        ClickControlSketch(
          metre: common, sounding: 0b1111, currentBeat: nil, bpm: 66, marking: "Andante, 66")
      }
    }

    static var running: some View {
      page {
        ClickControlSketch(
          metre: common, sounding: 0b1111, currentBeat: 1, bpm: 72, isRunning: true)
      }
    }

    static var longest: some View {
      page {
        ClickControlSketch(
          metre: long, sounding: 0b0100_1001_0010, currentBeat: nil, bpm: 120,
          marking: "Allegro moderato, 120")
        ClickControlSketch(
          metre: long, sounding: 0b0100_1001_0010, currentBeat: 3, bpm: 168, isRunning: true)
      }
      .dynamicTypeSize(.xxxLarge)
    }

    static var noTempo: some View {
      page {
        ClickControlSketch(metre: common, sounding: 0b1111, currentBeat: nil, bpm: 96)
      }
    }

    static var unavailable: some View {
      page {
        ClickControlSketch(
          metre: common, sounding: 0b1111, currentBeat: nil, bpm: 96, unavailable: true)
      }
    }

    // One tall picture per question, captioned in the preview only.

    static func dotSizes(largest: Bool) -> some View {
      let sizes: [(String, CGFloat)] = [
        ("10", 10), ("8", IntradaSpacing.controlGap), ("6", IntradaSpacing.small),
      ]
      return flatPage {
        ForEach(metres.filter { $0.name == "9/8" || $0.name == "12/8" }, id: \.name) { m in
          ForEach(sizes, id: \.0) { label, size in
            caption("\(m.name), dot \(label) pt")
            ClickControlSketch(
              metre: m.metre, sounding: mask(Int(m.metre.beats)), currentBeat: m.ring, bpm: 168,
              isRunning: true, dotSize: size)
          }
        }
      }
      .dynamicTypeSize(largest ? .xxxLarge : .large)
    }

    static func beatsPerLine(largest: Bool, dot: CGFloat) -> some View {
      flatPage {
        ForEach(metres, id: \.name) { m in
          caption(m.name)
          ClickControlSketch(
            metre: m.metre, sounding: mask(Int(m.metre.beats)), currentBeat: m.ring, bpm: 120,
            isRunning: true, dotSize: dot)
        }
      }
      .dynamicTypeSize(largest ? .xxxLarge : .large)
    }

    static func ringShift(dot: CGFloat) -> some View {
      flatPage {
        ForEach(metres.filter { ["4/4", "6/8", "7/8", "12/8"].contains($0.name) }, id: \.name) {
          m in
          caption("\(m.name), centred row")
          states(m, dot: dot, pinned: false)
        }
        ForEach(metres.filter { ["4/4", "12/8"].contains($0.name) }, id: \.name) { m in
          caption("\(m.name), ring pinned at the trailing edge")
          states(m, dot: dot, pinned: true)
        }
      }
    }

    private static func states(
      _ m: (name: String, metre: Metre, marking: String, ring: Int), dot: CGFloat, pinned: Bool
    ) -> some View {
      VStack(spacing: IntradaSpacing.controlGap) {
        ClickControlSketch(
          metre: m.metre, sounding: mask(Int(m.metre.beats)), currentBeat: nil, bpm: 66,
          marking: m.marking, dotSize: dot, ringPinned: pinned)
        ClickControlSketch(
          metre: m.metre, sounding: mask(Int(m.metre.beats)), currentBeat: m.ring, bpm: 120,
          isRunning: true, dotSize: dot, ringPinned: pinned)
      }
    }

    private static func caption(_ text: String) -> some View {
      Text(text).font(IntradaFont.small).foregroundStyle(IntradaColor.inkSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func flatPage<Content: View>(@ViewBuilder _ content: () -> Content)
      -> some View
    {
      VStack(spacing: IntradaSpacing.controlGap) { content() }
        .padding(IntradaSpacing.card)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(IntradaColor.paperTop)
    }

    private static func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
      VStack(spacing: IntradaSpacing.section) { content() }
        .padding(IntradaSpacing.card)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RadialGradient.playerPaper)
    }
  }

  /// Tap the button to see the pill change width as the click starts and stops.
  private struct LiveSketch: View {
    let metre: Metre
    let marking: String
    @State private var running = false
    @State private var bpm = 120

    var body: some View {
      VStack(spacing: IntradaSpacing.section) {
        ClickControlSketch(
          metre: metre, sounding: 0b1011_0110_1101, currentBeat: running ? 2 : nil, bpm: bpm,
          marking: marking, isRunning: running, onTempo: { bpm = $0 })
        Button(running ? "Stop" : "Start") { running.toggle() }
      }
      .padding(IntradaSpacing.card)
      .frame(maxHeight: .infinity, alignment: .top)
      .background(RadialGradient.playerPaper)
    }
  }

  #Preview("Stopped") { ClickControlSketchStates.stopped }
  #Preview("Running") { ClickControlSketchStates.running }
  #Preview("Longest case, largest text") { ClickControlSketchStates.longest }
  #Preview("No tempo marking") { ClickControlSketchStates.noTempo }
  #Preview("Unavailable") { ClickControlSketchStates.unavailable }
  #Preview("Dot sizes, default text") { ClickControlSketchStates.dotSizes(largest: false) }
  #Preview("Dot sizes, largest text") { ClickControlSketchStates.dotSizes(largest: true) }
  #Preview("Ring shift, stopped and running") {
    ClickControlSketchStates.ringShift(dot: IntradaSpacing.controlGap)
  }
  #Preview("Live, 4/4, tap to toggle") {
    LiveSketch(metre: ClickControlSketchStates.common, marking: "Andante, 66")
  }
  #Preview("Live, 12/8, tap to toggle") {
    LiveSketch(metre: ClickControlSketchStates.long, marking: "Allegro moderato, 120")
  }
#endif
