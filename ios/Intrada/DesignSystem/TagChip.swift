import SwiftUI

/// A tag chip. `.sunken` (recessed fill) is for chips inside a card; `.outlined`
/// (card fill + hairline) is for chips on bare paper, where they need their own
/// definition. Pass `onRemove` for an editable chip with a ✕.
struct TagChip: View {
  @HotReload private var hotReload
  /// `highlighted` and `emphasised` are the two type badges (#3278).
  enum Style { case sunken, outlined, highlighted, emphasised }

  @Environment(\.marker) private var marker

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
      KeyText.text(text, isType ? .badge : .smallMedium)
        .foregroundStyle(style == .highlighted ? IntradaColor.onMarker : IntradaColor.inkSecondary)
        .lineLimit(1)
      if removable {
        Image(systemName: "xmark")
          .iconSize(.badge, weight: .semibold)
          .foregroundStyle(IntradaColor.inkFaintIcon)
      }
    }
    .padding(
      .vertical,
      style != .sunken ? IntradaSpacing.segmentGap : (removable ? IntradaSpacing.xSmall : 3)
    )
    .padding(
      .horizontal,
      style != .sunken ? 10 : (removable ? 9 : IntradaSpacing.controlGap)
    )
    .background(fill, in: Capsule(style: .circular))
    .overlay {
      if let edge { Capsule(style: .circular).strokeBorder(edge, lineWidth: 1) }
    }
  }

  private var isType: Bool { style == .highlighted || style == .emphasised }

  private var fill: Color {
    switch style {
    case .sunken: IntradaColor.surfaceSunken
    case .outlined, .emphasised: IntradaColor.cardFill
    case .highlighted: marker
    }
  }

  private var edge: Color? {
    switch style {
    case .sunken, .highlighted: nil
    case .outlined: IntradaColor.hairline
    case .emphasised: IntradaColor.inkFainter
    }
  }
}
