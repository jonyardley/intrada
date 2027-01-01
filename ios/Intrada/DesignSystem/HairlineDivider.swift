import SwiftUI

struct HairlineDivider: View {
  @HotReload private var hotReload
  var axis: Axis = .horizontal
  var colour: Color = IntradaColor.hairline

  var body: some View {
    Rectangle().fill(colour)
      .frame(width: axis == .vertical ? 1 : nil, height: axis == .horizontal ? 1 : nil)
  }
}

extension View {
  /// Pads a row in a list drawn straight on the paper. The outer edges stay bare, so
  /// the gap to the label above and the section below is the screen's own (#2706).
  func openListRowPadding(at index: Int, of count: Int) -> some View {
    padding(.top, index == 0 ? 0 : IntradaSpacing.cardCompact)
      .padding(.bottom, index == count - 1 ? 0 : IntradaSpacing.cardCompact)
  }
}
