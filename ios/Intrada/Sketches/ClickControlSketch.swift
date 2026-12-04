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

    var body: some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        startButton
        settingsRing
      }
    }

    // ── Start button ──

    private var startButton: some View {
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
      .frame(minWidth: 0, maxWidth: .infinity, minHeight: 44)
      .clipShape(Capsule())
      .background(isRunning ? marker : IntradaColor.surfaceSunken, in: Capsule())
      .overlay {
        Capsule().inset(by: 0.5).stroke(
          isRunning ? Color.clear : IntradaColor.divider, lineWidth: 1)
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
      let beatGap = fit == .full ? IntradaSpacing.controlGap : IntradaSpacing.controlGap / 2
      let ranges = groupRanges
      return HStack(spacing: fit == .full ? IntradaSpacing.controlGap : IntradaSpacing.cardCompact)
      {
        ForEach(ranges.indices, id: \.self) { g in
          HStack(spacing: beatGap) {
            ForEach(ranges[g], id: \.self) { beat in
              BeatDot(sounding: sounding & (1 << UInt16(beat)) != 0, current: beat == currentBeat)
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
  #Preview("No tempo marking") { ClickControlSketchStates.noTempo }
  #Preview("Unavailable") { ClickControlSketchStates.unavailable }
#endif
