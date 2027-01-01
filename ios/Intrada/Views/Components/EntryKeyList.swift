import SharedTypes
import SwiftUI

/// The keys one entry is planned in (#2249, #3104). Each tick goes to the core
/// at once and the screen stays open, like Today's keys on Practice.
struct EntryKeyList: View {
  @HotReload private var hotReload
  let entryId: String
  @Environment(Store.self) private var store

  private var keysView: EntryKeysView? {
    store.viewModel?.buildingSetlist?.entryKeys.first { $0.entryId == entryId }
  }

  private var choices: [KeyChoiceView] { keysView?.keys ?? [] }
  private var chosen: [Key?] { (keysView?.chosen ?? []).map(\.key) }

  private var footer: String {
    choices.contains { $0.key == nil }
      ? "Tick every key to practise. With none ticked, the written key is used. Add more keys on the piece's page."
      : "Tick every key to practise. Add more keys on the piece's page."
  }

  var body: some View {
    ZStack {
      IntradaColor.paperTop.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
          VStack(spacing: 0) {
            ForEach(Array(choices.enumerated()), id: \.element.label) { index, choice in
              if index > 0 { HairlineDivider().padding(.leading, IntradaSpacing.card) }
              TickRow(
                label: choice.label, caption: choice.caption,
                chosen: chosen.contains(choice.key),
                identifier: "entryKey.row", toggle: { toggle(choice.key) })
            }
          }
          .cardSurface()
          Text(footer)
            .font(IntradaFont.small)
            .foregroundStyle(IntradaColor.inkSecondary)
            .padding(.horizontal, IntradaSpacing.controlGap)
        }
        .padding(IntradaSpacing.card)
      }
    }
    .navigationTitle("Keys")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func toggle(_ tapped: Key?) {
    var keys = chosen
    if let at = keys.firstIndex(of: tapped) {
      keys.remove(at: at)
    } else {
      keys.append(tapped)
    }
    store.send(.session(.setEntryKeys(entryId: entryId, keys: keys)))
  }
}
