import SwiftUI

extension View {
  /// The one look for a secondary action in words, such as "Change" or "Add a note".
  func plainAction() -> some View {
    font(IntradaFont.label).foregroundStyle(IntradaColor.ink)
  }
}
