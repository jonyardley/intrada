import SharedTypes
import SwiftUI

struct PracticeDefaultsSection: View {
  @HotReload private var hotReload
  let defaults: PracticeDefaults
  let limits: LimitsView
  let onSave: (PracticeDefaults) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SectionTitle("Practice defaults")
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
          FieldLabel("Metronome starts on")
          SegmentedPills(
            options: [ClickStart.everyBeat, .twoAndFour],
            selection: Binding(
              get: { defaults.click },
              set: {
                save(
                  PracticeDefaults(
                    click: $0, sessionLengthMins: defaults.sessionLengthMins,
                    startWithWarmUp: defaults.startWithWarmUp, itemMinutes: defaults.itemMinutes))
              }),
            label: \.title,
            identifier: { "profile.click.\($0.identifierSuffix)" },
            font: IntradaFont.segment,
            layout: .fullWidthTrack)
        }
        .padding(IntradaSpacing.card)
        HairlineDivider()
          .padding(.leading, IntradaSpacing.card)
        SessionLengthControl(
          title: "Session length",
          lengthMins: defaults.sessionLengthMins ?? limits.sessionLengthDefaultMins,
          limits: limits,
          identifier: "profile.sessionLength",
          // The core keeps a saved default on the 5 minute step, so a typed 37 would be refused (#3043).
          typing: false
        ) {
          save(
            PracticeDefaults(
              click: defaults.click, sessionLengthMins: $0,
              startWithWarmUp: defaults.startWithWarmUp, itemMinutes: defaults.itemMinutes))
        }
        .padding(IntradaSpacing.card)
        HairlineDivider()
          .padding(.leading, IntradaSpacing.card)
        itemTime
          .padding(IntradaSpacing.card)
        HairlineDivider()
          .padding(.leading, IntradaSpacing.card)
        SwitchRow(
          title: "Start with a warm-up",
          isOn: Binding(
            get: { defaults.startWithWarmUp },
            set: {
              save(
                PracticeDefaults(
                  click: defaults.click, sessionLengthMins: defaults.sessionLengthMins,
                  startWithWarmUp: $0, itemMinutes: defaults.itemMinutes))
            }),
          identifier: "profile.startWithWarmUp.toggle"
        )
        .padding(IntradaSpacing.card)
      }
      .cardSurface()
      Text("New sessions start with these. Change them in the session.")
        .font(IntradaFont.small)
        .foregroundStyle(IntradaColor.inkSecondary)
    }
  }

  private var itemTime: some View {
    let minutes = Int(defaults.itemMinutes ?? limits.itemMinutesDefaultMins)
    return VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      FieldLabel("Item time")
      ScoreStepper(
        score: minutes, caption: .unit("minutes"),
        range: Int(limits.plannedDurationMinMins)...Int(limits.plannedDurationMaxMins),
        step: 1, figure: IntradaFont.timer(32), typing: true,
        accessibilityLabel: "Item time",
        accessibilityValue: SessionLengthControl.spokenMinutes(minutes)
      ) { next in
        save(
          PracticeDefaults(
            click: defaults.click, sessionLengthMins: defaults.sessionLengthMins,
            startWithWarmUp: defaults.startWithWarmUp, itemMinutes: UInt16(clamping: next)))
      }
      .accessibilityIdentifier("profile.itemTime.stepper")
      .frame(maxWidth: .infinity)
    }
  }

  private func save(_ next: PracticeDefaults) {
    guard next != defaults else { return }
    onSave(next)
  }
}

extension ClickStart {
  fileprivate var title: String {
    switch self {
    case .everyBeat: ClickPreset.everyBeat.title
    case .twoAndFour: ClickPreset.backbeat.title
    }
  }

  fileprivate var identifierSuffix: String {
    switch self {
    case .everyBeat: "everyBeat"
    case .twoAndFour: "twoAndFour"
    }
  }
}
