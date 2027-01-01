import SwiftUI

/// The marker primary action bar (builder start, reflection save,
/// practise-this). Generic label content so icons can lead or trail. Only a
/// Start button is `lifted`.
struct BrandBarButton<Label: View>: View {
  @HotReload private var hotReload
  private let lifted: Bool
  private let action: () -> Void
  private let label: Label
  @Environment(\.marker) private var marker

  init(
    lifted: Bool = false, action: @escaping () -> Void, @ViewBuilder label: () -> Label
  ) {
    self.lifted = lifted
    self.action = action
    self.label = label()
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: IntradaSpacing.controlGap) { label }
        .font(IntradaFont.button)
        .foregroundStyle(IntradaColor.onMarker)
        .frame(maxWidth: .infinity)
        .padding(.vertical, IntradaSpacing.card)
        .background {
          // On the shape alone, or the label would cast a shadow too.
          RoundedRectangle(cornerRadius: IntradaRadius.card)
            .fill(marker)
            .dropShadow(lifted ? .startEdge : .none)
            .dropShadow(lifted ? .startDrop : .none)
        }
    }
    .buttonStyle(.plain)
  }
}
