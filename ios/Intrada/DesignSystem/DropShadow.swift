import SwiftUI

extension View {
  func dropShadow(_ token: IntradaShadow) -> some View {
    shadow(color: token.color, radius: token.radius, y: token.y)
  }
}
