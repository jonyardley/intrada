import SwiftUI

/// 16pt input minimum avoids iOS zoom-on-focus (CLAUDE.md iOS rules).
struct FormField: View {
  @HotReload private var hotReload
  let label: String
  @Binding var text: String
  var placeholder: String = ""
  var axis: Axis = .horizontal
  var keyboard: UIKeyboardType = .default
  var autocapitalization: TextInputAutocapitalization = .sentences
  var faulted: Bool = false
  var identifier: String = ""
  /// A line under the value saying what the field takes.
  var note: String?

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
      FieldLabel(label, tint: faulted ? IntradaColor.danger : IntradaColor.inkSecondary)
      TextField(placeholder, text: $text, axis: axis)
        .font(IntradaFont.body)
        .foregroundStyle(IntradaColor.ink)
        .keyboardType(keyboard)
        .textInputAutocapitalization(autocapitalization)
        .accessibilityHint(hint)
        .accessibilityIdentifier(identifier)
      if let note {
        Text(note)
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
      }
    }
    .padding(.vertical, IntradaSpacing.cardCompact)
    .padding(.horizontal, IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .faultWash(faulted)
  }

  private var hint: String {
    FaultMark.spoken(faulted)
  }
}
