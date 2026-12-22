import SharedTypes
import SwiftUI

struct KindSegment: View {
  @HotReload private var hotReload
  @Binding var selection: ItemKind

  var body: some View {
    VStack(spacing: IntradaSpacing.controlGap) {
      SegmentedPills(
        options: [.piece, .exercise], selection: $selection, label: \.label,
        hint: \.caption, font: IntradaFont.segment, layout: .fullWidthTrack)

      Text(selection.caption)
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
        .multilineTextAlignment(.center)
        .accessibilityHidden(true)  // spoken as the focused pill's hint instead
    }
  }
}
