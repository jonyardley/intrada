import SwiftUI

/// A small bordered action that sits inside a row beside its content, such as
/// "Link" on a Used in row.
struct CapsuleActionButton: View {
  @HotReload private var hotReload
  let title: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(IntradaFont.badge)
        .foregroundStyle(IntradaColor.accent)
        .padding(.horizontal, IntradaSpacing.controlGap)
        .padding(.vertical, IntradaSpacing.segmentGap)
        .background(
          RoundedRectangle(cornerRadius: IntradaRadius.card)
            .fill(IntradaColor.surfaceSunken)
            .stroke(IntradaColor.divider, lineWidth: 1))
    }
    .buttonStyle(.plain)
  }
}
