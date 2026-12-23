import SwiftUI

struct MoveOnCard: View {
  @HotReload private var hotReload
  let caption: String
  var name: String?
  var timeUp: Bool = false
  let action: () -> Void

  @Environment(\.marker) private var marker

  var body: some View {
    Button(action: action) {
      HStack(spacing: IntradaSpacing.cardCompact) {
        VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
          Text(caption)
            .font(IntradaFont.label)
            .foregroundStyle(timeUp || name == nil ? IntradaColor.ink : IntradaColor.inkSecondary)
          if let name {
            Text(name)
              .font(IntradaFont.cardTitle)
              .foregroundStyle(IntradaColor.ink)
              .lineLimit(2)
          }
        }
        .multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        Image(systemName: "chevron.right")
          .font(IntradaFont.bodyMedium)
          .foregroundStyle(IntradaColor.ink)
          .accessibilityHidden(true)
      }
      .padding(.horizontal, IntradaSpacing.card)
      .padding(.vertical, IntradaSpacing.cardCompact)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .cardSurface(fill: timeUp ? marker : nil)
      .cardShadow()
      .contentShape(Rectangle())
    }
    .buttonStyle(PressRebound())
    // Never squeezed when the player is full: the words above give way (#3213).
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityLabel(name.map { "\(caption), \($0)" } ?? caption)
  }
}

#if DEBUG
  #Preview("Move on card") {
    VStack(spacing: IntradaSpacing.section) {
      MoveOnCard(caption: "Next key", name: "G major") {}
      MoveOnCard(caption: "Time for the next key", name: "G major", timeUp: true) {}
      MoveOnCard(caption: "Finish session") {}
    }
    .padding(IntradaSpacing.section)
    .background(IntradaColor.paperTop)
  }
#endif
