import SwiftUI

/// The bar that holds the Start button at the foot of Practice and Build session.
struct StartBar<Content: View>: View {
  @HotReload private var hotReload
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) { content }
      .padding(.horizontal, IntradaSpacing.card)
      .padding(.top, IntradaSpacing.cardCompact)
      .padding(.bottom, IntradaSpacing.section)
      .background { PinnedPaper() }
      .overlay(alignment: .top) { HairlineDivider(colour: IntradaColor.divider) }
  }
}
