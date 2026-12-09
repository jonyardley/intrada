import SharedTypes
import SwiftUI

private let minimumTarget: CGFloat = 44

extension View {
  func browseTarget() -> some View {
    frame(minWidth: minimumTarget, minHeight: minimumTarget).contentShape(Rectangle())
  }
}

struct BrowseStarButton: View {
  let isOn: Bool
  let onToggle: () -> Void

  var body: some View {
    Button(action: onToggle) {
      Image(systemName: isOn ? "star.fill" : "star")
        .font(IntradaFont.smallMedium)
        .foregroundStyle(isOn ? IntradaColor.accent : IntradaColor.inkFaintIcon)
        .padding(.vertical, IntradaSpacing.small)
        .padding(.horizontal, 10)
        .overlay(Capsule().stroke(IntradaColor.divider, lineWidth: 1))
        .browseTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.star")
    .accessibilityLabel("Show priorities only")
    .accessibilityAddTraits(isOn ? [.isSelected] : [])
    .padding(.horizontal, -IntradaSpacing.xSmall)
  }
}

struct BrowseActionButtons: View {
  let sort: LibrarySort
  let tagCount: Int
  let searchRevealed: Bool
  let onSort: (LibrarySort) -> Void
  let onTags: () -> Void
  let onSearch: () -> Void

  var body: some View {
    HStack(spacing: 0) {
      controls
    }
    .padding(.trailing, -IntradaSpacing.controlGap)
  }

  @ViewBuilder private var controls: some View {
    LibrarySortMenu(current: sort, onChange: onSort)
      .accessibilityIdentifier("browse.sort")
    Button(action: onTags) {
      Image(
        systemName: tagCount == 0
          ? "line.3.horizontal.decrease.circle"
          : "line.3.horizontal.decrease.circle.fill"
      )
      .font(IntradaFont.smallMedium)
      .foregroundStyle(tagCount == 0 ? IntradaColor.inkFaintIcon : IntradaColor.accent)
      .browseTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.tags")
    .accessibilityLabel("Filter by tag")
    .accessibilityValue(tagCount == 0 ? "Off" : "\(tagCount) selected")
    Button(action: onSearch) {
      Image(systemName: "magnifyingglass")
        .font(IntradaFont.smallMedium)
        .foregroundStyle(searchRevealed ? IntradaColor.accent : IntradaColor.inkFaintIcon)
        .browseTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.search")
    .accessibilityLabel("Search")
  }
}
