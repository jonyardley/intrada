import SwiftUI

private let minimumTapTarget: CGFloat = 44

extension View {
  /// Gives a small control a 44 point tap area that takes its own layout space.
  func tapTarget() -> some View {
    frame(minWidth: minimumTapTarget, minHeight: minimumTapTarget).contentShape(Rectangle())
  }
}

/// Lays out `[control, drawn]`: the control sits at 44 points on every axis, while
/// the stack takes the drawn view's size on `keepingLayout`, so neighbours do not move.
private struct TapTargetLayout: Layout {
  let keepingLayout: Axis.Set

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let drawn = subviews[1].sizeThatFits(proposal)
    return CGSize(
      width: keepingLayout.contains(.horizontal) ? drawn.width : max(drawn.width, minimumTapTarget),
      height: keepingLayout.contains(.vertical)
        ? drawn.height : max(drawn.height, minimumTapTarget))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let drawn = subviews[1].sizeThatFits(.unspecified)
    let target = ProposedViewSize(
      width: max(drawn.width, minimumTapTarget), height: max(drawn.height, minimumTapTarget))
    let centre = CGPoint(x: bounds.midX, y: bounds.midY)
    subviews[0].place(at: centre, anchor: .center, proposal: target)
    subviews[1].place(at: centre, anchor: .center, proposal: .unspecified)
  }
}

/// A 44 point tap area that leaves the layout as drawn on `keepingLayout` (#3197).
/// `control` builds the tappable view from the drawn one and must give it its own
/// 44 point frame with `tapTarget()`; the drawn copy only reserves the layout space.
struct TapTargetFrame<Drawn: View, Control: View>: View {
  var keepingLayout: Axis.Set = [.horizontal, .vertical]
  @ViewBuilder let drawn: () -> Drawn
  @ViewBuilder let control: (Drawn) -> Control

  var body: some View {
    TapTargetLayout(keepingLayout: keepingLayout) {
      control(drawn())
      drawn().hidden()
    }
  }
}

/// A `Button` whose 44 point tap area leaves the layout as drawn on `keepingLayout`.
struct TapButton<Label: View>: View {
  var keepingLayout: Axis.Set = [.horizontal, .vertical]
  let action: () -> Void
  @ViewBuilder let label: () -> Label

  var body: some View {
    TapTargetFrame(
      keepingLayout: keepingLayout, drawn: label,
      control: { drawn in Button(action: action) { drawn.tapTarget() } })
  }
}
