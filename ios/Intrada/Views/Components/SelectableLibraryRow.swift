import SharedTypes
import SwiftUI

/// A library row that toggles membership: checkmark and accent stroke once
/// added. Shared by the two add sheets (#1103) so the added-state treatment
/// can't drift between them.
struct SelectableLibraryRow: View {
  @HotReload private var hotReload
  let item: LibraryItemView
  let added: Bool
  let addHint: String
  let removeHint: String
  var showsType: Bool = true
  let action: () -> Void

  @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 28

  var body: some View {
    Button(action: action) {
      LibraryItemCard(
        item: item, trailingGutter: markWidth + IntradaSpacing.controlGap, showsType: showsType
      )
      .overlay(alignment: .trailing) {
        Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
          .iconSize(.control)
          .foregroundStyle(added ? IntradaColor.accent : IntradaColor.inkFaintIcon)
          .padding(.trailing, IntradaSpacing.card)
          .accessibilityHidden(true)
      }
      .overlay(
        RoundedRectangle(cornerRadius: IntradaRadius.card)
          .stroke(IntradaColor.accent, lineWidth: 2).opacity(added ? 1 : 0))
    }
    .buttonStyle(.plain)
    .accessibilityValue(added ? "Added" : "Not added")
    .accessibilityHint(added ? removeHint : addHint)
    .accessibilityIdentifier("libraryPicker.row")
  }
}
