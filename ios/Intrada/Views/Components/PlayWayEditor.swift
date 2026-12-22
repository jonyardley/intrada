import SharedTypes
import SwiftUI

struct PlayWayChoices {
  let variations: [PickerVariationView]
}

struct PlayWayEditor: View {
  @HotReload private var hotReload
  let row: FinishRowView
  let choices: PlayWayChoices
  let onChange: (DraftWay) -> Void

  @Environment(\.showsVariations) private var showsVariations

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      if showsVariations && !choices.variations.isEmpty {
        group("Variations") {
          ChoiceGrid(
            options: choices.variations.map(\.id), isOn: { row.variationIds.contains($0) },
            label: variationLabel, identifier: "reflection.wayVariation"
          ) { id in
            var next = way
            if let at = next.variationIds.firstIndex(of: id) {
              next.variationIds.remove(at: at)
            } else {
              next.variationIds.append(id)
            }
            onChange(next)
          }
        }
      }
    }
    .padding(IntradaSpacing.cardCompact)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardSurface(cornerRadius: IntradaRadius.card)
  }

  private func group(_ title: String, @ViewBuilder _ grid: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      FieldLabel(title)
        .accessibilityAddTraits(.isHeader)
      grid()
    }
  }

  private var way: DraftWay {
    DraftWay(playId: row.playId, key: row.key, variationIds: row.variationIds)
  }

  private func variationLabel(_ id: String) -> String {
    choices.variations.first { $0.id == id }?.label ?? ""
  }
}
