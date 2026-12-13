import SwiftUI

/// One row of a sheet's tick list: a circle that fills when chosen, the
/// label, and an optional caption beneath it.
struct TickRow: View {
  /// A quiet text action on the row, drawn at the caption's size.
  struct Action {
    let title: String
    let perform: () -> Void
  }

  let label: String
  var caption: String? = nil
  let chosen: Bool
  /// Off when the row is tapped for something other than choosing it.
  var showsTick = true
  /// Sits in the caption line, after the caption, with its own 44 point target.
  var captionAction: Action? = nil
  /// Names what a tap on the whole row does, at the row's trailing edge.
  var trailingLabel: String? = nil
  let identifier: String
  let toggle: () -> Void

  var body: some View {
    Button {
      toggle()
      Haptic.selection.play()
    } label: {
      HStack(spacing: IntradaSpacing.cardCompact) {
        if showsTick {
          Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
            .iconSize(.control)
            .foregroundStyle(chosen ? IntradaColor.ink : IntradaColor.inkFaintIcon)
        }
        VStack(alignment: .leading, spacing: 3) {
          KeyText.text(label, .body)
            .foregroundStyle(IntradaColor.ink)
          captionLine
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        if let trailingLabel {
          Text(trailingLabel)
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.ink)
        }
      }
      .padding(.vertical, IntradaSpacing.cardCompact)
      .padding(.horizontal, IntradaSpacing.card)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(caption.map { "\(label), \($0)" } ?? label)
    .accessibilityAddTraits(chosen && showsTick ? .isSelected : [])
    .accessibilityIdentifier(identifier)
    .accessibilityActions {
      if let captionAction {
        Button(captionAction.title, action: captionAction.perform)
      }
    }
  }

  @ViewBuilder private var captionLine: some View {
    if caption != nil || captionAction != nil {
      HStack(spacing: IntradaSpacing.card) {
        if let caption {
          Text(caption)
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
        if let captionAction {
          captionButton(captionAction)
        }
      }
    }
  }

  /// The 44 point target is laid out behind the word, so the row keeps its
  /// height, as GlobalBanner's dismiss does (#2687).
  private func captionButton(_ action: Action) -> some View {
    Button(action: action.perform) {
      Text(action.title)
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.ink)
        .background {
          Color.clear
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
    }
    .buttonStyle(.plain)
  }
}
