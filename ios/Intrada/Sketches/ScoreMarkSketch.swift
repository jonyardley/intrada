#if DEBUG
  import SwiftUI

  // ── Score mark options for #3197: every mark takes a 44 point tap ──

  /// What each option shares: the range, the haptic, and the adjustable action of ScoreSelector.
  private struct MarkAccess: ViewModifier {
    let score: Int
    let range: ClosedRange<Int>
    let label: String
    let onSelect: (UInt8?) -> Void

    func body(content: Content) -> some View {
      content
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(score == 0 ? "none yet" : "\(score) of \(range.upperBound)")
        .accessibilityAdjustableAction { direction in
          switch direction {
          case .increment where score < range.upperBound:
            Haptic.selection.play()
            onSelect(UInt8(max(score + 1, range.lowerBound)))
          case .decrement where score > 0:
            Haptic.selection.play()
            onSelect(score <= range.lowerBound ? nil : UInt8(score - 1))
          default:
            break
          }
        }
    }
  }

  private struct MarkBox: View {
    let value: Int
    let score: Int
    let height: CGFloat
    let onSelect: (UInt8?) -> Void

    var body: some View {
      let filled = score >= value
      Button {
        Haptic.selection.play()
        onSelect(score == value ? nil : UInt8(value))
      } label: {
        Text("\(value)")
          .font(IntradaFont.badge)
          .foregroundStyle(filled ? IntradaColor.onAccent : IntradaColor.inkSecondary)
          .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
          .background(
            RoundedRectangle(cornerRadius: IntradaRadius.card)
              .fill(filled ? AnyShapeStyle(IntradaColor.accent) : AnyShapeStyle(Color.clear))
          )
          .overlay(
            RoundedRectangle(cornerRadius: IntradaRadius.card)
              .strokeBorder(IntradaColor.divider, lineWidth: 1.5)
              .opacity(filled ? 0 : 1)
          )
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  /// A. Ten boxes in one row, 44 tall. Each is about 32 wide drawn.
  struct ScoreMarksTallRow: View {
    let score: Int
    let range: ClosedRange<Int>
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    var body: some View {
      HStack(spacing: IntradaSpacing.xSmall) {
        ForEach(Array(range), id: \.self) {
          MarkBox(value: $0, score: score, height: 44, onSelect: onSelect)
        }
      }
      .modifier(MarkAccess(score: score, range: range, label: label, onSelect: onSelect))
    }
  }

  /// B. Two rows of five, each at least 44 by 44.
  struct ScoreMarksTwoRows: View {
    let score: Int
    let range: ClosedRange<Int>
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    var body: some View {
      let marks = Array(range)
      let half = (marks.count + 1) / 2
      VStack(spacing: IntradaSpacing.controlGap) {
        ForEach([Array(marks.prefix(half)), Array(marks.dropFirst(half))], id: \.self) { row in
          HStack(spacing: IntradaSpacing.controlGap) {
            ForEach(row, id: \.self) {
              MarkBox(value: $0, score: score, height: 44, onSelect: onSelect)
            }
          }
        }
      }
      .modifier(MarkAccess(score: score, range: range, label: label, onSelect: onSelect))
    }
  }

  /// C. A slider with the chosen mark in a ScoreRing beside it. Touch down or drag anywhere on
  /// the 44 tall track to pick the nearest mark; a Clear button replaces tap-to-clear.
  struct ScoreMarksSlider: View {
    let score: Int
    let range: ClosedRange<Int>
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    private let thumb: CGFloat = 28

    var body: some View {
      VStack(alignment: .trailing, spacing: 0) {
        HStack(spacing: IntradaSpacing.card) {
          ScoreRing(score: score == 0 ? nil : score, size: 64)
          track.frame(height: 64)
        }
        Button("Clear") {
          Haptic.selection.play()
          onSelect(nil)
        }
        .font(IntradaFont.small)
        .foregroundStyle(score == 0 ? IntradaColor.inkSecondary : IntradaColor.ink)
        .disabled(score == 0)
        .frame(minWidth: 44, minHeight: 44)
      }
      .modifier(MarkAccess(score: score, range: range, label: label, onSelect: onSelect))
    }

    private var track: some View {
      GeometryReader { geo in
        let steps = CGFloat(range.count - 1)
        let usable = geo.size.width - thumb
        let x = { (mark: Int) in thumb / 2 + usable * CGFloat(mark - range.lowerBound) / steps }
        ZStack(alignment: .leading) {
          Capsule().fill(IntradaColor.divider).frame(height: 4)
          if score > 0 {
            Capsule().fill(IntradaColor.accent)
              .frame(width: x(score), height: 4)
          }
          ForEach(Array(range), id: \.self) { mark in
            Circle()
              .fill(score >= mark && score > 0 ? IntradaColor.onAccent : IntradaColor.divider)
              .frame(width: 4, height: 4)
              .position(x: x(mark), y: geo.size.height / 2)
          }
          if score > 0 {
            Circle().fill(IntradaColor.accent)
              .frame(width: thumb, height: thumb)
              .position(x: x(score), y: geo.size.height / 2)
          }
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0).onChanged { drag in
            let raw = (drag.location.x - thumb / 2) / usable * steps
            let mark = range.lowerBound + Int(raw.rounded())
            let next = min(max(mark, range.lowerBound), range.upperBound)
            guard next != score else { return }
            Haptic.selection.play()
            onSelect(UInt8(next))
          }
        )
      }
    }
  }

  // ── The states each option is drawn in ──

  struct ScoreMarkSketchStates<Mark: View>: View {
    let mark: (Int, String) -> Mark

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        state("Overall, not scored") { overall(0) }
        state("Overall, mark 4") { overall(4) }
        state("Overall, top mark 10") { overall(10) }
        state("Confidence under a long piece title, mark 4") { perPlay }
      }
      .padding(IntradaSpacing.card)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(PaperBackground())
    }

    private func overall(_ score: Int) -> some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        FieldLabel("Overall")
        mark(score, "Overall confidence")
      }
    }

    private var perPlay: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        HStack(alignment: .top) {
          Text("Nocturne in E flat major, Opus 9 number 2, slow movement")
            .font(IntradaFont.bodyMedium)
            .foregroundStyle(IntradaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
          Spacer()
          Text("12m 40s")
            .font(IntradaFont.figure)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
        Text("Piece")
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
        Text("Confidence")
          .font(IntradaFont.bodyMedium)
          .foregroundStyle(IntradaColor.ink)
        mark(4, "Confidence for the Nocturne")
        Text("Add a note")
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.accent)
          .frame(minHeight: 44, alignment: .leading)
      }
    }

    private func state(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.small) {
        Text(title)
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
        content()
      }
    }
  }

  extension ScoreMarkSketchStates where Mark == ScoreMarksTallRow {
    static var optionA: ScoreMarkSketchStates<ScoreMarksTallRow> {
      .init { ScoreMarksTallRow(score: $0, range: 1...10, label: $1) }
    }
  }

  extension ScoreMarkSketchStates where Mark == ScoreMarksTwoRows {
    static var optionB: ScoreMarkSketchStates<ScoreMarksTwoRows> {
      .init { ScoreMarksTwoRows(score: $0, range: 1...10, label: $1) }
    }
  }

  extension ScoreMarkSketchStates where Mark == ScoreMarksSlider {
    static var optionC: ScoreMarkSketchStates<ScoreMarksSlider> {
      .init { ScoreMarksSlider(score: $0, range: 1...10, label: $1) }
    }
  }

  #Preview("A. Taller boxes in one row") { ScoreMarkSketchStates.optionA }
  #Preview("B. Two rows of five") { ScoreMarkSketchStates.optionB }
  #Preview("C. Slider with the mark shown large") { ScoreMarkSketchStates.optionC }
#endif
