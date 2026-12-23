import SwiftUI

extension View {
  /// The feathered highlighter under a page title (#1676), drawn left to right
  /// up to `progress`, or a small one behind a single word (#3201).
  func markerSwipe(
    progress: CGFloat = 1, strength: MarkerSwipe.Strength = .full, size: MarkerSwipe.Size = .title
  ) -> some View {
    modifier(MarkerSwipe(progress: progress, strength: strength, size: size))
  }
}

struct MarkerSwipe: ViewModifier {
  enum Strength { case full, pale }
  enum Size { case title, small }

  let progress: CGFloat
  let strength: Strength
  let size: Size
  @Environment(\.marker) private var marker

  func body(content: Content) -> some View {
    content.background {
      RoundedRectangle(cornerRadius: cornerRadius)
        .fill(
          LinearGradient(
            stops: [
              .init(color: .clear, location: 0.50),
              .init(color: colour.opacity(IntradaOpacity.soft), location: 0.53),
              .init(color: colour, location: 0.58),
              .init(color: colour, location: 0.89),
              .init(color: colour.opacity(IntradaOpacity.soft), location: 0.93),
              .init(color: .clear, location: 0.96),
            ],
            startPoint: .top, endPoint: .bottom
          )
        )
        .scaleEffect(x: progress, anchor: .leading)
    }
  }

  private var colour: Color {
    switch strength {
    case .full: marker
    case .pale: marker.opacity(IntradaOpacity.soft)
    }
  }

  private var cornerRadius: CGFloat {
    switch size {
    case .title: IntradaRadius.card
    case .small: IntradaRadius.swipe
    }
  }
}
