import SwiftUI

/// The inline reveal list shared by `AutocompleteField` and `TagChipInput`:
/// a hairline-topped column of tappable suggestions over a sunken fill. The
/// owner supplies the matches, leading glyph, pick action, and a11y hint.
struct InlineSuggestionList: View {
  @HotReload private var hotReload
  let matches: [String]
  let systemImage: String
  let accessibilityHint: (String) -> String
  let onPick: (String) -> Void

  var body: some View {
    VStack(spacing: 0) {
      HairlineDivider()
      ForEach(matches, id: \.self) { suggestion in
        Button {
          onPick(suggestion)
          Haptic.selection.play()
        } label: {
          HStack(spacing: IntradaSpacing.controlGap) {
            Image(systemName: systemImage)
              .font(IntradaFont.secondary)
              .foregroundStyle(IntradaColor.inkFaintIcon)
            Text(suggestion)
              .font(IntradaFont.body)
              .foregroundStyle(IntradaColor.ink)
            Spacer(minLength: 0)
          }
          .padding(.vertical, IntradaSpacing.cardCompact)
          .padding(.horizontal, IntradaSpacing.card)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(accessibilityHint(suggestion))
        .accessibilityIdentifier("suggestion.row")

        if suggestion != matches.last {
          HairlineDivider().padding(.leading, IntradaSpacing.card)
        }
      }
    }
    .background(IntradaColor.surfaceSunken.opacity(IntradaOpacity.soft))
  }
}
