import SwiftUI

/// A wrapping row of tag chips for list rows: up to `limit` tags plus a `+N`
/// overflow chip, so a card with many tags stays the same height as one with few.
/// `showAllUpTo` lets a short list show in full and caps only a longer one.
struct TagPills: View {
  let tags: [String]
  var limit: Int = 3
  var showAllUpTo: Int?

  private var shown: [String] {
    if let showAllUpTo, tags.count <= showAllUpTo { return tags }
    return Array(tags.prefix(limit))
  }

  var body: some View {
    let shown = shown
    let overflow = tags.count - shown.count
    FlowLayout(spacing: IntradaSpacing.small) {
      ForEach(Array(shown.enumerated()), id: \.offset) { TagChip($0.element) }
      if overflow > 0 {
        TagChip("+\(overflow)")
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Tags: \(tags.joined(separator: ", "))")
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        TagPills(tags: ["classical", "piano"])
        TagPills(tags: ["jazz", "improv", "bebop", "ii-V-I", "comping"])
        TagPills(tags: ["C", "D", "E", "F"], showAllUpTo: 4)
        TagPills(tags: ["C", "D", "E", "F", "G"], showAllUpTo: 4)
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
