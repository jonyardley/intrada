import SwiftUI

/// Wrapping flow layout: places subviews left-to-right and wraps to a new line
/// when the current row is full. Used for tag chips, which grow with content
/// and shouldn't be clipped or forced onto one scrolling line.
struct FlowLayout: Layout {
  var spacing: CGFloat = IntradaSpacing.small

  // The parent snaps the width it hands back to the pixel grid, so a row that
  // filled the measured width can arrive a fraction short (#3182).
  static let widthTolerance: CGFloat = 0.5

  static func wraps(x: CGFloat, width: CGFloat, maxWidth: CGFloat) -> Bool {
    x > 0 && x + width > maxWidth + widthTolerance
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
    let maxWidth = proposal.width ?? .infinity
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rowHeight: CGFloat = 0
    var widest: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if Self.wraps(x: x, width: size.width, maxWidth: maxWidth) {
        x = 0
        y += rowHeight + spacing
        rowHeight = 0
      }
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
      widest = max(widest, x - spacing)
    }
    return CGSize(width: min(maxWidth, widest), height: y + rowHeight)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    var x = bounds.minX
    var y = bounds.minY
    var rowHeight: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if Self.wraps(x: x - bounds.minX, width: size.width, maxWidth: bounds.width) {
        x = bounds.minX
        y += rowHeight + spacing
        rowHeight = 0
      }
      subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
  }
}
