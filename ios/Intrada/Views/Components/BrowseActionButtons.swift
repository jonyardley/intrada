import SharedTypes
import SwiftUI

struct BrowseStarButton: View {
  @HotReload private var hotReload
  let isOn: Bool
  let onToggle: () -> Void

  var body: some View {
    Button(action: onToggle) {
      Image(systemName: isOn ? "star.fill" : "star")
        .font(IntradaFont.smallMedium)
        .foregroundStyle(isOn ? IntradaColor.onAccent : IntradaColor.ink)
        .padding(.vertical, IntradaSpacing.small)
        .padding(.horizontal, IntradaSpacing.controlGap)
        .background { capsule }
        .tapTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.star")
    .accessibilityLabel("Show priorities only")
    .accessibilityAddTraits(isOn ? [.isSelected] : [])
    .padding(.leading, -IntradaSpacing.small)
    .padding(.trailing, -IntradaSpacing.xSmall)
  }

  @ViewBuilder private var capsule: some View {
    if isOn {
      Capsule(style: .circular).fill(IntradaColor.ink)
    } else {
      Capsule(style: .circular).strokeBorder(IntradaColor.divider, lineWidth: 1)
    }
  }
}

struct BrowseActionButtons: View {
  @HotReload private var hotReload
  let sort: LibrarySort
  let tagCount: Int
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
      .foregroundStyle(IntradaColor.ink)
      .tapTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.tags")
    .accessibilityLabel("Filter by tag")
    .accessibilityValue(tagCount == 0 ? "Off" : "\(tagCount) selected")
    Button(action: onSearch) {
      Image(systemName: "magnifyingglass")
        .font(IntradaFont.smallMedium)
        .foregroundStyle(IntradaColor.ink)
        .tapTarget()
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("browse.search")
    .accessibilityLabel("Search")
  }
}
