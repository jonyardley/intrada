import SwiftUI

/// The library's search field, revealed by the magnifier button in
/// `LibraryScreen`'s header. Cancel clears the text and resigns focus, which the
/// screen reads to tuck the bar away again.
struct LibrarySearchBar: View {
  @HotReload private var hotReload
  @Binding var text: String
  var focused: FocusState<Bool>.Binding
  var onCancel: () -> Void

  var body: some View {
    HStack(spacing: IntradaSpacing.controlGap) {
      HStack(spacing: IntradaSpacing.controlGap) {
        Image(systemName: "magnifyingglass")
          .iconSize(.inline, weight: .medium)
          .foregroundStyle(IntradaColor.inkFaintIcon)
        TextField("Search library", text: $text)
          .font(IntradaFont.body)
          .foregroundStyle(IntradaColor.ink)
          .focused(focused)
          .submitLabel(.search)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("Search library")
          .accessibilityIdentifier("browse.searchField")
        if !text.isEmpty {
          Button {
            text = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
              .iconSize(.inline)
              .foregroundStyle(IntradaColor.inkFaintIcon)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Clear search")
        }
      }
      .padding(.vertical, IntradaSpacing.controlGap)
      .padding(.horizontal, IntradaSpacing.cardCompact)
      .background(Capsule(style: .continuous).fill(IntradaColor.cardFill))
      .overlay(Capsule(style: .continuous).strokeBorder(IntradaColor.hairline, lineWidth: 1))

      Button("Cancel", action: onCancel)
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(IntradaColor.accent)
        .buttonStyle(.plain)
    }
  }
}

#if DEBUG
  private struct LibrarySearchBarPreview: View {
    @HotReload private var hotReload
    @State private var text = "clair"
    @FocusState private var focused: Bool
    var body: some View {
      ZStack {
        PaperBackground()
        LibrarySearchBar(text: $text, focused: $focused, onCancel: { text = "" })
          .padding(IntradaSpacing.card)
      }
    }
  }

  #Preview {
    LibrarySearchBarPreview()
  }
#endif
