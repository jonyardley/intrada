import IntradaCoreFFI
import SharedTypes
import SwiftUI

/// The Focus Player's metronome: one start pill and a round settings button
/// beside it (T43). Tempo is set by dragging the pill or by VoiceOver's swipe.
struct ClickControl: View {
  @HotReload private var hotReload
  let bpm: Int
  let metre: Metre
  let step: Int
  /// The core's band in the metre's beat value, which the drag stops at (#2225).
  let band: ClosedRange<Int>
  let isRunning: Bool
  let unavailable: Bool
  /// False once `bpm` is moved off what the item seeded: a stopped pill with no
  /// marking then reads the tempo rather than "Metronome".
  let atSeededTempo: Bool
  /// The item's declared tempo marking, such as "Andante". Nil names the click instead.
  let marking: String?
  let sounding: UInt16
  /// The audio clock's beat; nil settles the ring (snapshots, Reduce Motion).
  let currentBeat: (() -> Int?)?
  let onToggle: () -> Void
  let onStep: (Int) -> Void
  /// The drag's absolute target, unlike `onStep`'s relative nudge (#1823).
  let onDragChange: (Int) -> Void
  let onSettings: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.marker) private var marker
  @ScaledMetric(relativeTo: .caption) private var dividerHeight: CGFloat = 16
  @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 28
  private let initiallyDragging: Bool

  /// Must stay at or above `ClickEngine.leadInSeconds`, or a commit inside
  /// the previous restart's lead-in cancels it before it ever sounds, and
  /// the click goes silent for the whole drag (#1823). Not `private`, so
  /// `ClickControlTests` can assert the invariant directly.
  static let commitInterval: Duration = .milliseconds(
    Int(ClickEngine.leadInSeconds * 1000) + 20)

  init(
    bpm: Int, metre: Metre = Metre(beats: 4, unit: 4, groups: nil), step: Int,
    band: ClosedRange<Int>, isRunning: Bool, unavailable: Bool, atSeededTempo: Bool,
    marking: String?, sounding: UInt16 = 0b1111, currentBeat: (() -> Int?)? = nil,
    onToggle: @escaping () -> Void, onStep: @escaping (Int) -> Void,
    onDragChange: @escaping (Int) -> Void, onSettings: @escaping () -> Void = {},
    initiallyDragging: Bool = false
  ) {
    self.bpm = bpm
    self.metre = metre
    self.step = step
    self.band = band
    self.isRunning = isRunning
    self.unavailable = unavailable
    self.atSeededTempo = atSeededTempo
    self.marking = marking
    self.sounding = sounding
    self.currentBeat = currentBeat
    self.onToggle = onToggle
    self.onStep = onStep
    self.onDragChange = onDragChange
    self.onSettings = onSettings
    self.initiallyDragging = initiallyDragging
  }

  var body: some View {
    HStack(spacing: IntradaSpacing.controlGap) {
      pill
      TempoStepButton(
        systemImage: "slider.horizontal.3", label: "Metronome settings",
        isEnabled: !unavailable, ringSize: 44, haptic: .impact,
        accessibilityValue: ClickBeatDots.spokenValue(metre: metre, sounding: sounding),
        accessibilityHint: "Choose the time signature and which beats sound",
        accessibilityIdentifier: "click.settings", action: onSettings
      )
      .layoutPriority(1)
    }
    .frame(maxWidth: .infinity)
    .animation(reduceMotion ? nil : IntradaMotion.snappy, value: isRunning)
    .animation(reduceMotion ? nil : IntradaMotion.snappy, value: bpm)
  }

  // ── Start pill ──

  private enum Layout { case roomy, tight, short }

  private var pill: some View {
    DragValue(
      value: bpm, step: step, range: band, tap: .action(onToggle),
      accessibilityLabel: isRunning ? "Stop the metronome" : "Start the metronome",
      accessibilityValue: spokenValue, accessibilityIdentifier: "click.toggle",
      restingFill: isRunning ? marker : .clear,
      restingBorder: isRunning ? .clear : IntradaColor.divider,
      showsGlyph: !unavailable,
      commitInterval: Self.commitInterval, initiallyDragging: initiallyDragging,
      onAdjust: onStep, onChange: onDragChange
    ) { shown, dragging in
      ViewThatFits(in: .horizontal) {
        content(.roomy, shown, dragging)
        content(.tight, shown, dragging)
        content(.short, shown, dragging)
        content(.short, shown, dragging, truncating: true)
      }
    }
  }

  private func content(
    _ layout: Layout, _ shown: Int, _ dragging: Bool, truncating: Bool = false
  ) -> some View {
    HStack(spacing: layout == .roomy ? IntradaSpacing.cardCompact : IntradaSpacing.controlGap) {
      startDisc
      if !unavailable {
        leading(layout)
      }
      readout(shown, dragging, truncating: truncating)
    }
  }

  private var startDisc: some View {
    let colour = unavailable ? IntradaColor.inkFainter : IntradaColor.ink
    return Circle()
      .strokeBorder(colour, lineWidth: 1)
      .frame(width: disc, height: disc)
      .overlay {
        Image(systemName: isRunning ? "stop.fill" : "play.fill")
          .iconSize(.caption)
          .foregroundStyle(colour)
      }
  }

  /// The time signature or the beat dots, then the divider before the tempo.
  @ViewBuilder private func leading(_ layout: Layout) -> some View {
    if isRunning {
      ClickBeatDots(
        metre: metre, sounding: sounding,
        fit: layout == .roomy ? .full : (layout == .tight ? .compact : .grouped),
        currentBeat: currentBeat)
      divider
    } else if layout != .short {
      Text(TempoUnit.metreLabel(metre))
        .font(IntradaFont.label)
        .monospacedDigit()
        .foregroundStyle(IntradaColor.inkSecondary)
        .lineLimit(1)
        .fixedSize()
      divider
    }
  }

  private var divider: some View {
    Rectangle().fill(IntradaColor.divider).frame(width: 1, height: dividerHeight)
  }

  @ViewBuilder private func readout(_ shown: Int, _ dragging: Bool, truncating: Bool)
    -> some View
  {
    let colour =
      unavailable ? IntradaColor.danger : (dragging ? IntradaColor.accent : IntradaColor.ink)
    Group {
      switch reading(dragging: dragging) {
      case .unavailable:
        Text("Metronome unavailable").lineLimit(1).fixedSize()
      case .marking(let marking):
        HStack(spacing: 0) {
          if truncating {
            Text(marking).lineLimit(1).truncationMode(.tail)
          } else {
            Text(marking).lineLimit(1).fixedSize()
          }
          Text(", ").fixedSize()
          tempoNumber(shown)
        }
      case .metronome:
        Text("Metronome").lineLimit(1).fixedSize()
      case .tempo:
        HStack(spacing: 0) {
          Text(prefix(shown) + " ").fixedSize()
          tempoNumber(shown)
        }
      }
    }
    .font(IntradaFont.bodyMedium)
    .monospacedDigit()
    .foregroundStyle(colour)
  }

  private enum Reading: Equatable {
    case unavailable, metronome, tempo
    case marking(String)
  }

  /// The marking holds only while stopped on the piece's own tempo.
  private func reading(dragging: Bool) -> Reading {
    if unavailable { return .unavailable }
    guard !isRunning, atSeededTempo else { return .tempo }
    if let marking { return .marking(marking) }
    return dragging ? .tempo : .metronome
  }

  func readoutText(shown: Int, dragging: Bool) -> String {
    switch reading(dragging: dragging) {
    case .unavailable: "Metronome unavailable"
    case .marking(let marking): "\(marking), \(shown)"
    case .metronome: "Metronome"
    case .tempo: words(shown).text
    }
  }

  /// Three digits wide whatever the tempo, so the pill keeps its width while a
  /// drag crosses 99 and 100.
  private func tempoNumber(_ shown: Int) -> some View {
    Text("000").hidden().overlay(alignment: .leading) { Text("\(shown)") }.fixedSize()
  }

  /// The core's readout without its number, "♩ =" or "♪ =".
  private func prefix(_ shown: Int) -> String {
    let text = words(shown).text
    let number = String(shown)
    guard text.hasSuffix(number) else { return text }
    return String(text.dropLast(number.count)).trimmingCharacters(in: .whitespaces)
  }

  // A drag is out of VoiceOver's reach, so a swipe is the way to set the tempo (#1943).
  func adjust(_ direction: AccessibilityAdjustmentDirection) {
    switch direction {
    case .increment: onStep(step)
    case .decrement: onStep(-step)
    @unknown default: break
    }
  }

  var spokenValue: String {
    if unavailable { return "unavailable" }
    let tempo = "\(bpm) \(TempoUnit.spokenName(metre.unit)) beats per minute"
    let time = "\(TempoUnit.metreLabel(metre)) time"
    let named = isRunning || !atSeededTempo ? nil : marking
    return [named, tempo, time].compactMap { $0 }.joined(separator: ", ")
  }

  private func words(_ shown: Int) -> TempoWords {
    clickTempoWords(bpm: UInt16(clamping: shown), unit: metre.unit)
  }
}

#if DEBUG
  #Preview("Click control") {
    VStack(spacing: 32) {
      ForEach(0..<4, id: \.self) { state in
        ClickControl(
          bpm: state == 1 ? 72 : (state == 0 ? 66 : 96), step: LimitsView.preview.clickStep,
          band: LimitsView.preview.clickBand(unit: 4), isRunning: state == 1,
          unavailable: state == 3, atSeededTempo: state != 1,
          marking: state < 2 ? "Andante" : nil,
          onToggle: {}, onStep: { _ in }, onDragChange: { _ in })
      }
    }
    .padding()
    .background(RadialGradient.playerPaper)
  }
#endif
