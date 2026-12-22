import SwiftUI

/// The switch in a card row; bind it to the core's value when the setting is
/// one, so a refused write never shows (#1736).
struct SwitchRow: View {
  @HotReload private var hotReload
  let title: String
  let isOn: Binding<Bool>
  let identifier: String
  var leadingSymbol: String?

  var body: some View {
    Toggle(isOn: isOn) {
      HStack(spacing: IntradaSpacing.small) {
        if let leadingSymbol {
          Image(systemName: leadingSymbol)
            .iconSize(.inline)
            .foregroundStyle(IntradaColor.accent)
            .accessibilityHidden(true)
        }
        FieldLabel(title)
      }
    }
    .tint(IntradaColor.accent)
    .accessibilityIdentifier(identifier)
  }
}
