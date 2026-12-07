#if DEBUG
  import SharedTypes
  import SwiftUI

  // Default item time options for #3111: A stepper row, B preset pills, C one line

  private enum ItemTimeFixture {
    static let range = 5...60
    static let step = 5
    static let presets = [5, 10, 15, 20]
    static let start = 10
  }

  private struct SketchCard<Row: View>: View {
    @State private var click = ClickStart.everyBeat
    @State private var warmUp = true
    let limits = LimitsView.preview
    @ViewBuilder let row: Row

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionTitle("Practice defaults")
        VStack(alignment: .leading, spacing: 0) {
          VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
            FieldLabel("Metronome starts on")
            SegmentedPills(
              options: [ClickStart.everyBeat, .twoAndFour],
              selection: $click,
              label: {
                $0 == .everyBeat ? ClickPreset.everyBeat.title : ClickPreset.backbeat.title
              },
              font: IntradaFont.segment,
              layout: .fullWidthTrack)
          }
          .padding(IntradaSpacing.card)
          HairlineDivider().padding(.leading, IntradaSpacing.card)
          SessionLengthControl(
            title: "Session length", lengthMins: 30, limits: limits,
            identifier: "sketch.sessionLength", typing: false
          ) { _ in }
          .padding(IntradaSpacing.card)
          HairlineDivider().padding(.leading, IntradaSpacing.card)
          row
          HairlineDivider().padding(.leading, IntradaSpacing.card)
          SwitchRow(
            title: "Start with a warm-up", isOn: $warmUp, identifier: "sketch.warmUp"
          )
          .padding(IntradaSpacing.card)
        }
        .cardSurface()
        Text("New sessions start with these. Change them in the session.")
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
      }
      .padding(IntradaSpacing.card)
      .background(PaperBackground())
    }
  }

  struct ItemTimeOptionA: View {
    @State private var minutes = ItemTimeFixture.start

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        FieldLabel("Item time")
        ScoreStepper(
          score: minutes, caption: .unit("minutes"), range: ItemTimeFixture.range,
          step: ItemTimeFixture.step, figure: IntradaFont.timer(32), typing: false,
          accessibilityLabel: "Item time", accessibilityValue: "\(minutes) minutes"
        ) { minutes = $0 }
        .frame(maxWidth: .infinity)
      }
      .padding(IntradaSpacing.card)
    }
  }

  struct ItemTimeOptionB: View {
    @State private var minutes = ItemTimeFixture.start

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        FieldLabel("Item time")
        SegmentedPills(
          options: ItemTimeFixture.presets, selection: $minutes,
          label: { "\($0) min" }, font: IntradaFont.segment, layout: .fullWidthTrack)
      }
      .padding(IntradaSpacing.card)
    }
  }

  struct ItemTimeOptionC: View {
    @State private var minutes = ItemTimeFixture.start

    var body: some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        FieldLabel("Item time")
        Spacer(minLength: IntradaSpacing.controlGap)
        ScoreStepper(
          score: minutes, caption: .unit("min"), range: ItemTimeFixture.range,
          step: ItemTimeFixture.step, figure: IntradaFont.figure, typing: false,
          accessibilityLabel: "Item time", accessibilityValue: "\(minutes) minutes"
        ) { minutes = $0 }
      }
      .padding(IntradaSpacing.card)
    }
  }

  #Preview("Today") {
    PracticeDefaultsSection(
      defaults: PracticeDefaults(
        click: .everyBeat, sessionLengthMins: 30, startWithWarmUp: true, itemMinutes: nil),
      limits: .preview, onSave: { _ in }
    )
    .padding(IntradaSpacing.card)
    .background(PaperBackground())
  }

  #Preview("A: stepper row") { SketchCard { ItemTimeOptionA() } }
  #Preview("B: preset pills") { SketchCard { ItemTimeOptionB() } }
  #Preview("C: one line") { SketchCard { ItemTimeOptionC() } }
#endif
