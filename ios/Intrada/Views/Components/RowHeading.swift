import SharedTypes
import SwiftUI

/// A row's name over one grey line that starts with the type's icon. With no
/// words to follow it, the icon goes before the name, never alone on a line (#3278).
struct RowHeading: View {
  @HotReload private var hotReload
  let name: String
  let kind: ItemKind?
  let words: String?
  var starred: Bool = false
  var nameFont: Font = IntradaFont.cardTitle
  var wordsFace: KeyText.Face = .secondary

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
      line(showsIcon: words == nil) {
        title
          .font(nameFont)
          .foregroundStyle(IntradaColor.ink)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let words {
        line(showsIcon: true) {
          KeyText.text(Self.unbroken(words), wordsFace)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }

  private func line(showsIcon: Bool, @ViewBuilder text: () -> some View) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: IntradaSpacing.small) {
      if showsIcon, let kind { TypeIcon(kind: kind) }
      text()
    }
  }

  // Inside the text, so the star follows the last word when a long name wraps.
  private var title: Text {
    guard starred else { return Text(name) }
    let star = Text(Image(systemName: "star.fill")).font(IntradaFont.small)
    return Text("\(name)\u{00A0}\(star)")
  }

  private var spoken: String {
    [name, kind?.label, starred ? "a priority" : nil, words]
      .compactMap { $0 }.joined(separator: ", ")
  }

  /// Keeps the dot at the end of a wrapped line, never the start of the next.
  static func unbroken(_ words: String) -> String {
    words.replacingOccurrences(of: " · ", with: "\u{00A0}· ")
  }
}

#if DEBUG
  #Preview {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      RowHeading(name: "Clair de Lune", kind: .piece, words: "Claude Debussy", starred: true)
      RowHeading(name: "Hanon No. 1", kind: .exercise, words: nil)
    }
    .padding(IntradaSpacing.card)
  }
#endif
