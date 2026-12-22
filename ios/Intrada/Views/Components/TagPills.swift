import SwiftUI

/// A row of tag chips for list rows: up to `limit` tags plus a `+N` overflow
/// chip, so a card with many tags stays the same height as one with few.
/// `showAllUpTo` lets a short list show in full and wraps onto more lines;
/// without it the row stays a single line.
struct TagPills: View {
  @HotReload private var hotReload
  let tags: [String]
  var limit: Int = 3
  var showAllUpTo: Int?

  private var shown: [String] {
    if let showAllUpTo, tags.count <= showAllUpTo { return tags }
    return Array(tags.prefix(limit))
  }

  @ViewBuilder
  private func chips(_ shown: [String], _ overflow: Int) -> some View {
    ForEach(shown, id: \.self) { TagChip($0) }
    if overflow > 0 {
      TagChip("+\(overflow)")
    }
  }

  var body: some View {
    let shown = shown
    let overflow = tags.count - shown.count
    Group {
      if showAllUpTo != nil {
        FlowLayout(spacing: IntradaSpacing.small) { chips(shown, overflow) }
      } else {
        HStack(spacing: IntradaSpacing.small) { chips(shown, overflow) }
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
