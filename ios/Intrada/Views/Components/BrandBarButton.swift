import SwiftUI

/// The marker primary action bar (builder start, reflection save,
/// practise-this). Generic label content so icons can lead or trail.
struct BrandBarButton<Label: View>: View {
  @HotReload private var hotReload
  private let action: () -> Void
  private let label: Label
  @Environment(\.marker) private var marker

  init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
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
        .background(
          marker, in: RoundedRectangle(cornerRadius: IntradaRadius.card)
        )
        .dropShadow(.button)
    }
    .buttonStyle(.plain)
  }
}
