#if DEBUG
  import SwiftUI

  // ── Score mark options for #3197: Overall only; per play stays the ScoreStepper ──

  private let sketchRange = 1...10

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

  /// Filled is the musician's highlighter with an ink edge, so it never rests on colour alone (T3).
  private struct MarkBox: View {
    let value: Int
    let score: Int
    let onSelect: (UInt8?) -> Void
    @Environment(\.marker) private var marker

    var body: some View {
      let filled = score >= value
      Button {
        Haptic.selection.play()
        onSelect(score == value ? nil : UInt8(value))
      } label: {
        Text("\(value)")
          .font(IntradaFont.badge)
          .foregroundStyle(filled ? IntradaColor.onMarker : IntradaColor.inkSecondary)
          .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
          .background(
            RoundedRectangle(cornerRadius: IntradaRadius.card)
              .fill(filled ? marker : Color.clear)
          )
          .overlay(
            RoundedRectangle(cornerRadius: IntradaRadius.card)
              .strokeBorder(filled ? IntradaColor.ink : IntradaColor.divider, lineWidth: 1.5)
          )
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  /// A. Ten boxes in one row, 44 tall and about 32 wide.
  struct ScoreMarksTallRow: View {
    let score: Int
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    var body: some View {
      HStack(spacing: IntradaSpacing.xSmall) {
        ForEach(Array(sketchRange), id: \.self) {
          MarkBox(value: $0, score: score, onSelect: onSelect)
        }
      }
      .modifier(MarkAccess(score: score, range: sketchRange, label: label, onSelect: onSelect))
    }
  }

  /// B. Two rows of five, each about 65 by 44.
  struct ScoreMarksTwoRows: View {
    let score: Int
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    var body: some View {
      VStack(spacing: IntradaSpacing.controlGap) {
        ForEach([[1, 2, 3, 4, 5], [6, 7, 8, 9, 10]], id: \.self) { row in
          HStack(spacing: IntradaSpacing.controlGap) {
            ForEach(row, id: \.self) { MarkBox(value: $0, score: score, onSelect: onSelect) }
          }
        }
      }
      .modifier(MarkAccess(score: score, range: sketchRange, label: label, onSelect: onSelect))
    }
  }

  /// C. A slider with the mark in a ScoreRing. The touch sets the nearest mark at once, which on a
  /// scrolling screen means a scroll that starts on the track can set a score.
  struct ScoreMarksSlider: View {
    let score: Int
    let label: String
    var onSelect: (UInt8?) -> Void = { _ in }

    @Environment(\.marker) private var marker
    private let thumb: CGFloat = 28
    private let range = sketchRange

    var body: some View {
      VStack(spacing: 0) {
        HStack(spacing: IntradaSpacing.card) {
          ScoreRing(score: score == 0 ? nil : score, size: 64)
          track.frame(height: 64)
        }
        HStack {
          if score == 0 {
            Text("not scored")
              .font(IntradaFont.small)
              .foregroundStyle(IntradaColor.inkSecondary)
          }
          Spacer()
          Button("Clear") {
            Haptic.selection.play()
            onSelect(nil)
          }
          .font(IntradaFont.small)
          .foregroundStyle(score == 0 ? IntradaColor.inkSecondary : IntradaColor.ink)
          .disabled(score == 0)
          .frame(minWidth: 44, minHeight: 44)
        }
      }
      .modifier(MarkAccess(score: score, range: range, label: label, onSelect: onSelect))
    }

    private var track: some View {
      GeometryReader { geo in
        let steps = CGFloat(range.count - 1)
        let usable = geo.size.width - thumb
        let x = { (mark: Int) in thumb / 2 + usable * CGFloat(mark - range.lowerBound) / steps }
        let midY = geo.size.height / 2
        ZStack(alignment: .leading) {
          Capsule().fill(IntradaColor.divider).frame(height: 4)
          if score > 0 {
            Capsule().fill(IntradaColor.ink).frame(width: x(score), height: 4)
          }
          ForEach(Array(range), id: \.self) { mark in
            Circle()
              .fill(score >= mark && score > 0 ? IntradaColor.onAccent : IntradaColor.divider)
              .frame(width: 4, height: 4)
              .position(x: x(mark), y: midY)
          }
          Circle()
            .fill(score > 0 ? marker : IntradaColor.cardFill)
            .overlay(Circle().strokeBorder(IntradaColor.ink, lineWidth: 1.5))
            .frame(width: thumb, height: thumb)
            .position(x: x(score > 0 ? score : range.lowerBound), y: midY)
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0).onChanged { drag in
            let raw = (drag.location.x - thumb / 2) / usable * steps
            let next = min(
              max(range.lowerBound + Int(raw.rounded()), range.lowerBound), range.upperBound)
            guard next != score else { return }
            Haptic.selection.play()
            onSelect(UInt8(next))
          }
        )
      }
    }
  }

  // ── In place on Session complete ──

  enum ScoreMarkOption: CaseIterable {
    case today, tallRow, twoRows, slider

    @ViewBuilder func control(score: Int) -> some View {
      let label = "Overall confidence"
      switch self {
      case .today:
        ScoreSelector(score: score, range: sketchRange, accessibilityLabel: label) { _ in }
      case .tallRow: ScoreMarksTallRow(score: score, label: label)
      case .twoRows: ScoreMarksTwoRows(score: score, label: label)
      case .slider: ScoreMarksSlider(score: score, label: label)
      }
    }
  }

  /// Just the Overall row in three states, for the states picture.
  struct ScoreMarkSketchStates: View {
    let option: ScoreMarkOption

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        ForEach([(0, "Not scored"), (4, "Mark 4"), (10, "Top mark 10")], id: \.0) { score, title in
          VStack(alignment: .leading, spacing: IntradaSpacing.small) {
            Text(title).font(IntradaFont.small).foregroundStyle(IntradaColor.inkSecondary)
            VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
              FieldLabel("Overall")
              option.control(score: score)
            }
          }
        }
      }
      .padding(IntradaSpacing.card)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(PaperBackground())
      .marker(.coral)
    }
  }

  /// The screen from its title down: a play's stepper, the session note, Overall, Save and Discard.
  struct ScoreMarkSketchScreen: View {
    let option: ScoreMarkOption
    var score = 4

    var body: some View {
      ScreenScaffold(title: "Session complete") {
        ScrollView {
          VStack(alignment: .leading, spacing: IntradaSpacing.section) {
            VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
              Text("12m 40s").font(IntradaFont.pageTitle).foregroundStyle(IntradaColor.ink)
              Text("1 of 2 · ended early")
                .font(IntradaFont.secondary).foregroundStyle(IntradaColor.inkSecondary)
            }
            VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
              SectionTitle("What you played")
              VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
                HStack(alignment: .top) {
                  Text("Nocturne in E flat major, Opus 9 number 2, slow movement")
                    .font(IntradaFont.bodyMedium).foregroundStyle(IntradaColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                  Spacer()
                  Text("12m 40s").font(IntradaFont.figure).foregroundStyle(
                    IntradaColor.inkSecondary)
                }
                Text("Piece").font(IntradaFont.small).foregroundStyle(IntradaColor.inkSecondary)
                StepperRow {
                  StepperRowLabel("Confidence")
                } stepper: {
                  ScoreStepper(
                    score: 3, origin: .today, range: sketchRange,
                    accessibilityLabel: "Confidence for the Nocturne"
                  ) { _ in }
                }
                Text("Add a note").font(IntradaFont.small).foregroundStyle(IntradaColor.accent)
                  .frame(minHeight: 44, alignment: .leading)
              }
            }
            Text("A note on the whole session…")
              .font(IntradaFont.body).foregroundStyle(IntradaColor.inkSecondary)
              .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
              .padding(IntradaSpacing.cardCompact)
              .background(IntradaColor.cardFill)
              .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
              .overlay(
                RoundedRectangle(cornerRadius: IntradaRadius.card)
                  .stroke(IntradaColor.hairline, lineWidth: 1))
            VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
              FieldLabel("Overall")
              option.control(score: score)
            }
            VStack(spacing: IntradaSpacing.controlGap) {
              MarkerButton("Save session") {}
              Text("Discard").font(IntradaFont.bodyMedium).foregroundStyle(
                IntradaColor.inkSecondary)
            }
          }
          .padding(IntradaSpacing.card)
        }
      }
      .marker(.coral)
    }
  }

  #Preview("A. Taller boxes in one row") { ScoreMarkSketchScreen(option: .tallRow) }
  #Preview("B. Two rows of five") { ScoreMarkSketchScreen(option: .twoRows) }
  #Preview("C. Slider, not scored") { ScoreMarkSketchScreen(option: .slider, score: 0) }
  #Preview("C. Slider, largest text") {
    ScoreMarkSketchScreen(option: .slider).dynamicTypeSize(.xxxLarge)
  }
#endif
