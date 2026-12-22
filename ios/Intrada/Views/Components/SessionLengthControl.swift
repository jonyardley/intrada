import SharedTypes
import SwiftUI

/// Read straight from the core so a refused value never shows (#1736).
struct SessionLengthControl: View {
  @HotReload private var hotReload
  let title: String
  let lengthMins: UInt16
  let limits: LimitsView
  let identifier: String
  var typing = true
  let onChange: (UInt16) -> Void

  static func spokenMinutes(_ minutes: Int) -> String {
    "\(minutes) \(minutes == 1 ? "minute" : "minutes")"
  }

  var body: some View {
    let minutes = Int(lengthMins)
    VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      FieldLabel(title)
      ScoreStepper(
        score: minutes, caption: .unit("minutes"),
        range: Int(limits.sessionLengthMinMins)...Int(limits.sessionLengthMaxMins),
        step: Int(limits.sessionLengthStepMins), figure: IntradaFont.timer(32), typing: typing,
        accessibilityLabel: title, accessibilityValue: Self.spokenMinutes(minutes)
      ) { next in
        onChange(UInt16(clamping: next))
      }
      .accessibilityIdentifier("\(identifier).stepper")
      .frame(maxWidth: .infinity)
    }
  }
}
