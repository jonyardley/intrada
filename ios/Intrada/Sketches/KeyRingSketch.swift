#if DEBUG
  import SwiftUI

  // Options for #3102: the player's main ring split into one part per key.

  struct KeyRingFixture {
    let keys: [String]
    let current: Int
    let usedSecs: Int
    let shareSecs: Int

    var fills: [Double] {
      keys.indices.map { index in
        if index < current { return 1 }
        if index > current { return 0 }
        return min(Double(usedSecs) / Double(shareSecs), 1)
      }
    }

    var overMinutes: Int? {
      let minutes = (usedSecs - shareSecs) / 60
      return minutes >= 1 ? minutes : nil
    }

    static let threeKeys = KeyRingFixture(
      keys: ["C", "G", "D"], current: 0, usedSecs: 70, shareSecs: 200)
    static let fiveKeys = KeyRingFixture(
      keys: ["C", "G", "D", "A", "E"], current: 1, usedSecs: 70, shareSecs: 120)
    static let twoKeys = KeyRingFixture(
      keys: ["C", "G"], current: 0, usedSecs: 150, shareSecs: 300)
    static let overrun = KeyRingFixture(
      keys: ["C", "G", "D"], current: 1, usedSecs: 330, shareSecs: 200)
    static let longestLabel = KeyRingFixture(
      keys: ["E♭ melodic minor", "B♭ harmonic minor", "F♯ minor"], current: 1,
      usedSecs: 70, shareSecs: 200)
  }

  private struct KeyRingArc: Shape {
    let from: Double
    let to: Double

    func path(in rect: CGRect) -> Path {
      var path = Path()
      path.addArc(
        center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2,
        startAngle: .degrees(-90 + 360 * from), endAngle: .degrees(-90 + 360 * to),
        clockwise: false)
      return path
    }
  }

  private struct KeyRingCentre: View {
    let fixture: KeyRingFixture

    var body: some View {
      VStack(spacing: IntradaSpacing.xSmall) {
        Text(fixture.keys[fixture.current])
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .frame(maxWidth: 110)
        Text(SessionClock.clockDisplay(fixture.usedSecs))
          .font(IntradaFont.timer(48))
          .monospacedDigit()
          .foregroundStyle(IntradaColor.ink)
        Text("of \(SessionClock.clockDisplay(fixture.shareSecs))")
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
      }
    }
  }

  private struct KeyRingFrame<Ring: View>: View {
    let fixture: KeyRingFixture
    @ViewBuilder let ring: () -> Ring

    var body: some View {
      VStack(spacing: IntradaSpacing.controlGap) {
        ZStack {
          ring()
          KeyRingCentre(fixture: fixture)
        }
        .frame(width: 200, height: 200)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Key \(fixture.current + 1) of \(fixture.keys.count)")
        .accessibilityValue(
          "\(SessionClock.clockDisplay(fixture.usedSecs)) of \(SessionClock.clockDisplay(fixture.shareSecs))"
        )
        if let over = fixture.overMinutes {
          Text("\(over) min over")
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
    }
  }

  // A: separate arcs with a gap and a round end on each.
  struct KeyRingA: View {
    let fixture: KeyRingFixture
    private let line: CGFloat = 10
    private let radius: CGFloat = 82

    var body: some View {
      KeyRingFrame(fixture: fixture) {
        let count = fixture.keys.count
        let inset = (line / 2 + 3) / (2 * .pi * radius)
        ForEach(0..<count, id: \.self) { index in
          let start = Double(index) / Double(count) + inset
          let end = Double(index + 1) / Double(count) - inset
          let fill = fixture.fills[index]
          ZStack {
            KeyRingArc(from: start, to: end)
              .stroke(IntradaColor.track, style: StrokeStyle(lineWidth: line, lineCap: .round))
            if fill > 0 {
              KeyRingArc(from: start, to: start + (end - start) * fill)
                .stroke(IntradaColor.ink, style: StrokeStyle(lineWidth: line, lineCap: .round))
            }
          }
        }
        .frame(width: radius * 2, height: radius * 2)
      }
    }
  }

  // B: one continuous ring, thin ticks between parts, the current part thicker.
  struct KeyRingB: View {
    let fixture: KeyRingFixture
    private let thin: CGFloat = 8
    private let thick: CGFloat = 14
    private let radius: CGFloat = 82

    var body: some View {
      KeyRingFrame(fixture: fixture) {
        let count = fixture.keys.count
        let inset = 1.5 / (2 * .pi * radius)
        ForEach(0..<count, id: \.self) { index in
          let start = Double(index) / Double(count) + inset
          let end = Double(index + 1) / Double(count) - inset
          let fill = fixture.fills[index]
          let width = index == fixture.current ? thick : thin
          ZStack {
            KeyRingArc(from: start, to: end)
              .stroke(IntradaColor.track, style: StrokeStyle(lineWidth: width))
            if fill > 0 {
              KeyRingArc(from: start, to: start + (end - start) * fill)
                .stroke(IntradaColor.ink, style: StrokeStyle(lineWidth: width))
            }
          }
        }
        .frame(width: radius * 2, height: radius * 2)
      }
    }
  }

  // C: the keys as a thin outer ring of parts, today's whole ring inside for this key.
  struct KeyRingC: View {
    let fixture: KeyRingFixture
    private let outerLine: CGFloat = 4
    private let outerRadius: CGFloat = 96
    private let innerLine: CGFloat = 10
    private let innerRadius: CGFloat = 78

    var body: some View {
      KeyRingFrame(fixture: fixture) {
        let count = fixture.keys.count
        let inset = (outerLine / 2 + 3) / (2 * .pi * outerRadius)
        ForEach(0..<count, id: \.self) { index in
          let start = Double(index) / Double(count) + inset
          let end = Double(index + 1) / Double(count) - inset
          KeyRingArc(from: start, to: end)
            .stroke(
              index < fixture.current
                ? IntradaColor.inkSecondary
                : index == fixture.current ? IntradaColor.ink : IntradaColor.track,
              style: StrokeStyle(lineWidth: outerLine, lineCap: .round))
        }
        .frame(width: outerRadius * 2, height: outerRadius * 2)
        Circle()
          .stroke(IntradaColor.track, lineWidth: innerLine)
          .frame(width: innerRadius * 2, height: innerRadius * 2)
        KeyRingArc(from: 0, to: fixture.fills[fixture.current])
          .stroke(IntradaColor.ink, style: StrokeStyle(lineWidth: innerLine, lineCap: .round))
          .frame(width: innerRadius * 2, height: innerRadius * 2)
      }
    }
  }

  struct KeyRingCompare: View {
    let fixture: KeyRingFixture

    var body: some View {
      HStack(alignment: .top, spacing: IntradaSpacing.card) {
        column("A", KeyRingA(fixture: fixture))
        column("B", KeyRingB(fixture: fixture))
        column("C", KeyRingC(fixture: fixture))
      }
      .padding(IntradaSpacing.card)
      .background(PaperBackground())
    }

    private func column(_ name: String, _ ring: some View) -> some View {
      VStack(spacing: IntradaSpacing.cardCompact) {
        Text("Option \(name)")
          .font(IntradaFont.label)
          .foregroundStyle(IntradaColor.inkSecondary)
        ring
      }
    }
  }

  private struct KeyRingPreviewPage<Ring: View>: View {
    @ViewBuilder let ring: () -> Ring

    var body: some View {
      ZStack {
        PaperBackground()
        ring()
      }
    }
  }

  #Preview("A, three keys, first playing") {
    KeyRingPreviewPage { KeyRingA(fixture: .threeKeys) }
  }
  #Preview("A, five keys, one finished") {
    KeyRingPreviewPage { KeyRingA(fixture: .fiveKeys) }
  }
  #Preview("A, two keys") {
    KeyRingPreviewPage { KeyRingA(fixture: .twoKeys) }
  }
  #Preview("A, key run over") {
    KeyRingPreviewPage { KeyRingA(fixture: .overrun) }
  }
  #Preview("A, longest key label") {
    KeyRingPreviewPage { KeyRingA(fixture: .longestLabel) }
  }
  #Preview("B, three keys, first playing") {
    KeyRingPreviewPage { KeyRingB(fixture: .threeKeys) }
  }
  #Preview("B, five keys, one finished") {
    KeyRingPreviewPage { KeyRingB(fixture: .fiveKeys) }
  }
  #Preview("B, two keys") {
    KeyRingPreviewPage { KeyRingB(fixture: .twoKeys) }
  }
  #Preview("B, key run over") {
    KeyRingPreviewPage { KeyRingB(fixture: .overrun) }
  }
  #Preview("B, longest key label") {
    KeyRingPreviewPage { KeyRingB(fixture: .longestLabel) }
  }
  #Preview("C, three keys, first playing") {
    KeyRingPreviewPage { KeyRingC(fixture: .threeKeys) }
  }
  #Preview("C, five keys, one finished") {
    KeyRingPreviewPage { KeyRingC(fixture: .fiveKeys) }
  }
  #Preview("C, two keys") {
    KeyRingPreviewPage { KeyRingC(fixture: .twoKeys) }
  }
  #Preview("C, key run over") {
    KeyRingPreviewPage { KeyRingC(fixture: .overrun) }
  }
  #Preview("C, longest key label") {
    KeyRingPreviewPage { KeyRingC(fixture: .longestLabel) }
  }
#endif
