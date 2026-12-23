import SwiftUI

/// A tag chip. `.sunken` (recessed fill) is for chips inside a card; `.outlined`
/// (card fill + hairline) is for chips on bare paper, where they need their own
/// definition. Pass `onRemove` for an editable chip with a ✕.
struct TagChip: View {
  @HotReload private var hotReload
  enum Style { case sunken, outlined }

  let text: String
  var style: Style = .sunken
  var onRemove: (() -> Void)?

  init(_ text: String, style: Style = .sunken, onRemove: (() -> Void)? = nil) {
    self.text = text
    self.style = style
    self.onRemove = onRemove
  }

  var body: some View {
    if let onRemove {
      TapTargetFrame(
        drawn: { chip },
        control: { drawn in
          drawn
            .tapTarget()
            .onTapGesture(perform: onRemove)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            // `.isButton` so VoiceOver advertises the tap as activatable; a bare
            // onTapGesture isn't surfaced reliably (matches the KeyPicker convention).
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Double tap to remove")
            .accessibilityIdentifier("tagChip.remove")
        })
    } else {
      chip
    }
  }

  private var chip: some View {
    let removable = onRemove != nil
    return HStack(spacing: IntradaSpacing.segmentGap) {
      KeyText.text(text, .smallMedium)
        .foregroundStyle(IntradaColor.inkSecondary)
        .lineLimit(1)
      if removable {
        Image(systemName: "xmark")
          .iconSize(.badge, weight: .semibold)
          .foregroundStyle(IntradaColor.inkFaintIcon)
      }
    }
    .padding(
      .vertical,
      style == .outlined ? IntradaSpacing.segmentGap : (removable ? IntradaSpacing.xSmall : 3)
    )
    .padding(
      .horizontal,
      style == .outlined ? 10 : (removable ? 9 : IntradaSpacing.controlGap)
    )
    .background(
      style == .sunken ? IntradaColor.surfaceSunken : IntradaColor.cardFill,
      in: Capsule(style: .circular)
    )
    .overlay {
      if style == .outlined {
        Capsule(style: .circular).strokeBorder(IntradaColor.hairline, lineWidth: 1)
      }
    }
  }
}
