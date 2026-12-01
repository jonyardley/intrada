import SwiftUI

/// The Focus Player's round ink pause and resume button.
struct TransportButton: View {
  let systemImage: String
  let label: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .iconSize(.transport)
        .foregroundStyle(IntradaColor.onAccent)
        .frame(width: 78, height: 78)
        .background(IntradaColor.ink)
        .clipShape(Circle())
        .dropShadow(.transport)
    }
    .buttonStyle(PressRebound())
    .accessibilityLabel(label)
  }
}

#if DEBUG
  #Preview {
    TransportButton(systemImage: "pause.fill", label: "Pause") {}
      .padding(IntradaSpacing.section)
  }
#endif
