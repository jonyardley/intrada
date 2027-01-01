import SwiftUI

extension View {
  /// Flat white with no edge; Increase Contrast draws one. `keepsEdge` is for a
  /// surface someone types into or sets a value on, which always shows its hairline.
  func cardSurface(
    cornerRadius: CGFloat = IntradaRadius.card, fill: Color? = nil, keepsEdge: Bool = false
  ) -> some View {
    modifier(CardSurface(cornerRadius: cornerRadius, fill: fill, keepsEdge: keepsEdge))
  }
}

private struct CardSurface: ViewModifier {
  let cornerRadius: CGFloat
  let fill: Color?
  let keepsEdge: Bool
  @Environment(\.colorSchemeContrast) private var contrast

  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius)
    content
      .background(fill ?? IntradaColor.cardFill)
      .clipShape(shape)
      .overlay(shape.stroke(edge, lineWidth: 1))
  }

  private var edge: Color {
    contrast == .increased || !keepsEdge ? .cardEdge(contrast) : IntradaColor.hairline
  }
}

extension Color {
  /// A card's outline: none, or a clear one under Increase Contrast.
  static func cardEdge(_ contrast: ColorSchemeContrast) -> Color {
    contrast == .increased ? IntradaColor.inkFaintIcon : .clear
  }
}
