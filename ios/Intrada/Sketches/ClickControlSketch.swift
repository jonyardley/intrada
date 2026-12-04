#if DEBUG
  import IntradaCoreFFI
  import SharedTypes
  import SwiftUI

  // ── #1627 sketch, option C: one 44 point row, a start button and a settings ring ──

  struct ClickControlSketch: View {
    let metre: Metre
    let sounding: UInt16
    let currentBeat: Int?
    let bpm: Int
    var marking: String?
    var isRunning = false
    var unavailable = false

    @Environment(\.marker) private var marker
    @ScaledMetric(relativeTo: .caption) private var dividerHeight: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 28

    private enum Fit { case full, compact, bare }

    enum LongBarRule {
      /// Above six beats, one dot per group, on one row.
      case grouped
      /// Up to eight beats on one row; above eight, per-beat dots on a second line.
      case rows
    }

    var longBar = LongBarRule.grouped

    private var twoLine: Bool { isRunning && !unavailable && longBar == .rows && metre.beats > 8 }

    var body: some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        startButton
        settingsRing
      }
    }

    // ── Start button ──

    private var startButton: some View {
      VStack(spacing: IntradaSpacing.small) {
        dragValue
        if twoLine { dotRows }
      }
      .padding(.vertical, twoLine ? IntradaSpacing.small : 0)
      .frame(minWidth: 0, maxWidth: .infinity, minHeight: 44)
      .background(isRunning ? marker : IntradaColor.surfaceSunken, in: Capsule())
      .overlay {
        Capsule().strokeBorder(
          isRunning ? Color.clear : IntradaColor.divider, lineWidth: 1)
      }
    }

    private var dragValue: some View {
      DragValue(
        value: bpm, step: 2, range: 40...208, tap: .action({}),
        accessibilityLabel: isRunning ? "Stop the metronome" : "Start the metronome",
        accessibilityValue: "", accessibilityIdentifier: "click.toggle", onChange: { _ in }
      ) { _, _ in
        ViewThatFits(in: .horizontal) {
          content(.full)
          content(.compact)
          content(.bare)
        }
        .frame(minWidth: 0)
      }
      .disabled(unavailable)
    }

    private var dotRows: some View {
      let beats = Array(0..<Int(metre.beats))
      let rowSize = (beats.count + 1) / 2
      return VStack(spacing: IntradaSpacing.controlGap) {
        ForEach([Array(beats.prefix(rowSize)), Array(beats.dropFirst(rowSize))], id: \.first) {
          row in
          HStack(spacing: IntradaSpacing.controlGap) {
            ForEach(row, id: \.self) { beat in
              BeatDot(sounding: sounds(beat), current: beat == currentBeat)
            }
          }
        }
      }
    }

    private func content(_ fit: Fit) -> some View {
      HStack(spacing: IntradaSpacing.cardCompact) {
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
            if !twoLine { dots(fit) }
          } else if fit != .bare {
            Text(TempoUnit.metreLabel(metre))
              .font(IntradaFont.label)
              .monospacedDigit()
              .foregroundStyle(IntradaColor.inkSecondary)
              .lineLimit(1)
              .fixedSize()
          }
          if fit == .full && !twoLine {
            HairlineDivider(axis: .vertical, colour: IntradaColor.divider)
              .frame(height: dividerHeight)
          }
        }
        Text(tempoText)
          .font(IntradaFont.bodyMedium)
          .monospacedDigit()
          .foregroundStyle(unavailable ? IntradaColor.danger : IntradaColor.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
      }
    }

    private var tempoText: String {
      if unavailable { return "Metronome unavailable" }
      if isRunning { return clickTempoWords(bpm: UInt16(bpm), unit: metre.unit).text }
      return marking ?? "Metronome"
    }

    // ── Beat dots ──

    private func dots(_ fit: Fit) -> some View {
      let ranges = groupRanges
      let perGroup = longBar == .grouped && metre.beats > 6
      return HStack(
        spacing: perGroup || fit == .full ? IntradaSpacing.controlGap : IntradaSpacing.cardCompact
      ) {
        ForEach(ranges.indices, id: \.self) { g in
          if perGroup {
            BeatDot(
              sounding: ranges[g].contains(where: sounds),
              current: currentBeat.map(ranges[g].contains) ?? false)
          } else {
            HStack(
              spacing: fit == .full ? IntradaSpacing.controlGap : IntradaSpacing.controlGap / 2
            ) {
              ForEach(ranges[g], id: \.self) { beat in
                BeatDot(sounding: sounds(beat), current: beat == currentBeat)
              }
            }
          }
        }
      }
    }

    private func sounds(_ beat: Int) -> Bool { sounding & (1 << UInt16(beat)) != 0 }

    private var groupRanges: [Range<Int>] {
      let groups = metre.groups.map { $0.map(Int.init) } ?? [Int(metre.beats)]
      var start = 0
      return groups.map { group in
        defer { start += group }
        return start..<(start + group)
      }
    }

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

  // ── Fixtures and previews ──

  @MainActor enum ClickControlSketchStates {
    static let common = Metre(beats: 4, unit: 4, groups: nil)
    static let long = Metre(beats: 12, unit: 8, groups: [3, 3, 3, 3])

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

    static var sideBySide: some View {
      page {
        ClickControlSketch(
          metre: common, sounding: 0b1111, currentBeat: nil, bpm: 66, marking: "Andante, 66")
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

    static var shortDefault: some View { compare(longBars: false) }
    static var shortLargest: some View { compare(longBars: false).dynamicTypeSize(.xxxLarge) }
    static var longDefault: some View { compare(longBars: true) }
    static var longLargest: some View { compare(longBars: true).dynamicTypeSize(.xxxLarge) }

    private static func compare(longBars: Bool) -> some View {
      let metres: [(String, Metre, UInt16, Int)] = [
        ("4/4", common, 0b1111, 1),
        ("3/4", Metre(beats: 3, unit: 4, groups: nil), 0b111, 1),
        ("5/4", Metre(beats: 5, unit: 4, groups: [3, 2]), 0b11111, 3),
        ("6/8", Metre(beats: 6, unit: 8, groups: [3, 3]), 0b111111, 3),
        ("7/8", Metre(beats: 7, unit: 8, groups: [3, 2, 2]), 0b1111111, 3),
        ("8/8", Metre(beats: 8, unit: 8, groups: [3, 3, 2]), 0b11111111, 3),
        ("9/8", Metre(beats: 9, unit: 8, groups: [3, 3, 3]), 0b111111111, 4),
        ("12/8", long, 0b1111_1111_1111, 4),
      ]
      let shown = metres.filter { ($0.1.beats > 8) == longBars }
      return flatPage {
        ForEach(shown, id: \.0) { name, metre, sounding, beat in
          let same = metre.beats <= 6
          caption(same ? "\(name), both rules" : "\(name), rule A (grouped dots)")
          ClickControlSketch(
            metre: metre, sounding: sounding, currentBeat: beat, bpm: 120, isRunning: true)
          if !same {
            caption("\(name), rule D (rows)")
            ClickControlSketch(
              metre: metre, sounding: sounding, currentBeat: beat, bpm: 120, isRunning: true,
              longBar: .rows)
          }
        }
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

  #Preview("Stopped") { ClickControlSketchStates.stopped }
  #Preview("Running") { ClickControlSketchStates.running }
  #Preview("Stopped and running, ring position") { ClickControlSketchStates.sideBySide }
  #Preview("Longest case, largest text") { ClickControlSketchStates.longest }
  #Preview("Bars to eight beats, rules A and D, default text") {
    ClickControlSketchStates.shortDefault
  }
  #Preview("Bars to eight beats, rules A and D, largest text") {
    ClickControlSketchStates.shortLargest
  }
  #Preview("Nine and twelve beats, rules A and D, default text") {
    ClickControlSketchStates.longDefault
  }
  #Preview("Nine and twelve beats, rules A and D, largest text") {
    ClickControlSketchStates.longLargest
  }
  #Preview("No tempo marking") { ClickControlSketchStates.noTempo }
  #Preview("Unavailable") { ClickControlSketchStates.unavailable }
#endif
