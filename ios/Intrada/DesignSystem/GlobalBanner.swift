import SwiftUI

/// Full-width banner below the status bar for app-level conditions not tied to a
/// sheet. Dismissible when `onDismiss` is set; otherwise a persistent state.
struct GlobalBanner: View {
  @HotReload private var hotReload
  /// `.danger` is a refusal or a failed write; `.notice` is a true outcome that
  /// is not a failure (#1325).
  enum Tone {
    case danger
    case notice
  }

  /// A one-word way back, such as Undo, shown before the dismiss button.
  struct Action {
    let label: String
    let perform: () -> Void
  }

  let message: String
  var tone: Tone = .danger
  var action: Action?
  var onDismiss: (() -> Void)?

  var body: some View {
    // `.combine` flattens the buttons away, so re-expose them as accessibility
    // actions, otherwise VoiceOver can't reach them.
    bar.accessibilityElement(children: .combine)
      .accessibilityLabel(accessibilityText)
      .accessibilityActions {
        if let action {
          Button(action.label, action: action.perform)
        }
        if let onDismiss {
          Button("Dismiss", action: onDismiss)
        }
      }
      .accessibilityIdentifier("globalBanner")
  }

  private var bar: some View {
    HStack(alignment: .top, spacing: IntradaSpacing.controlGap) {
      Image(systemName: glyph)
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(ink)
      Text(message)
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, alignment: .leading)
      if let action {
        Button(action: action.perform) {
          Text(action.label)
            .font(IntradaFont.button)
            .foregroundStyle(IntradaColor.ink)
            .padding(.horizontal, IntradaSpacing.controlGap)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The 44pt target reaches into the bar's padding rather than growing the bar.
        .padding(.vertical, -IntradaSpacing.cardCompact)
        .accessibilityIdentifier("globalBanner.action")
      }
      if let onDismiss {
        Button(action: onDismiss) {
          Image(systemName: "xmark")
            .iconSize(.inline, weight: .medium)
            .foregroundStyle(ink)
            // A background lays out at the glyph's size, so the 44pt target leaves the drawn bar unchanged (#2687).
            .background {
              Color.clear
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                // Shifted into the card padding so the square stops short of Undo's target (#2687).
                .offset(x: IntradaSpacing.controlGap)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dismiss")
        .accessibilityIdentifier("globalBanner.dismiss")
      }
    }
    .padding(.horizontal, IntradaSpacing.card)
    .padding(.vertical, IntradaSpacing.cardCompact)
    .frame(maxWidth: .infinity)
    .background(fill)
    .overlay(alignment: .bottom) {
      if tone == .notice {
        HairlineDivider()
      }
    }
  }

  private var accessibilityText: String {
    switch tone {
    case .danger: message
    case .notice: "Note, " + message
    }
  }

  private var glyph: String {
    switch tone {
    case .danger: "exclamationmark.triangle.fill"
    case .notice: "info.circle"
    }
  }

  private var ink: Color {
    switch tone {
    case .danger: IntradaColor.danger
    case .notice: IntradaColor.inkSecondary
    }
  }

  private var fill: Color {
    switch tone {
    case .danger: IntradaColor.dangerBanner
    case .notice: IntradaColor.cardFill
    }
  }
}

#if DEBUG
  #Preview {
    VStack(spacing: 0) {
      GlobalBanner(message: "Couldn't delete that item.", onDismiss: {})
      GlobalBanner(message: "Storage unavailable · changes this session won't be saved.")
      GlobalBanner(
        message: "That metronome setting doesn't give a crotchet tempo, so this play has none.",
        tone: .notice, onDismiss: {})
      Spacer()
    }
    .background(IntradaColor.paperTop)
  }
#endif
