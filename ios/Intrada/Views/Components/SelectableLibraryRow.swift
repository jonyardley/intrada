import SharedTypes
import SwiftUI

/// A library row that toggles membership: a filled tick once added. Shared by
/// the two add sheets (#1103) so the added state can't drift between them.
struct SelectableLibraryRow: View {
  @HotReload private var hotReload
  let item: LibraryItemView
  let added: Bool
  let addHint: String
  let removeHint: String
  var namesOneKey: Bool = false
  let action: () -> Void

  @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 28

  var body: some View {
    Button(action: action) {
      LibraryItemCard(
        item: item, trailingGutter: markWidth + IntradaSpacing.controlGap, namesOneKey: namesOneKey
      )
      .overlay(alignment: .trailing) {
        TickMark(chosen: added)
          .padding(.trailing, IntradaSpacing.card)
      }
    }
    .buttonStyle(.plain)
    .accessibilityValue(added ? "Added" : "Not added")
    .accessibilityHint(added ? removeHint : addHint)
    .accessibilityIdentifier("libraryPicker.row")
  }
}
