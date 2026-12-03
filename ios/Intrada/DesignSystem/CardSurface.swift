import SwiftUI

extension View {
  func cardSurface(cornerRadius: CGFloat = IntradaRadius.card, fill: Color? = nil) -> some View {
    self
      .background(fill ?? IntradaColor.cardFill)
      .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
      .overlay(
        RoundedRectangle(cornerRadius: cornerRadius)
          .stroke(fill == nil ? IntradaColor.hairline : .clear, lineWidth: 1)
      )
  }
}
