import SwiftUI

extension View {
  /// The feathered highlighter under a page title (#1676), drawn left to right
  /// up to `progress`. `lastLineOnly` keeps it under the final line of text that
  /// wraps, rather than spread down the whole block (#3173).
  func markerSwipe(progress: CGFloat = 1, lastLineOnly: Bool = false) -> some View {
    modifier(MarkerSwipe(progress: progress, lastLineOnly: lastLineOnly))
  }
}

private struct MarkerSwipe: ViewModifier {
  let progress: CGFloat
  let lastLineOnly: Bool
  @Environment(\.marker) private var marker
  @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 22

  func body(content: Content) -> some View {
    content.background(alignment: .bottom) {
      RoundedRectangle(cornerRadius: IntradaRadius.card)
        .fill(
          LinearGradient(
            stops: [
              .init(color: .clear, location: 0.50),
              .init(color: marker.opacity(IntradaOpacity.soft), location: 0.53),
              .init(color: marker, location: 0.58),
              .init(color: marker, location: 0.89),
              .init(color: marker.opacity(IntradaOpacity.soft), location: 0.93),
              .init(color: .clear, location: 0.96),
            ],
            startPoint: .top, endPoint: .bottom
          )
        )
        .frame(height: lastLineOnly ? lineHeight : nil)
        .scaleEffect(x: progress, anchor: .leading)
    }
  }
}
