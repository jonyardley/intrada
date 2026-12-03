#if DEBUG
  import SharedTypes
  import SwiftUI

  // ── The card under pause that moves on (#3010, look B) ──

  struct MoveOnCard: View {
    let caption: String
    let name: String
    var timeUp: Bool = false
    let action: () -> Void

    @Environment(\.marker) private var marker

    var body: some View {
      Button(action: action) {
        HStack(spacing: IntradaSpacing.cardCompact) {
          VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
            Text(caption)
              .font(IntradaFont.small)
              .foregroundStyle(timeUp ? IntradaColor.onMarker : IntradaColor.inkSecondary)
            Text(name)
              .font(IntradaFont.cardTitle)
              .foregroundStyle(timeUp ? IntradaColor.onMarker : IntradaColor.ink)
          }
          .multilineTextAlignment(.leading)
          Spacer(minLength: 0)
          Image(systemName: "chevron.right")
            .font(IntradaFont.bodyMedium)
            .foregroundStyle(timeUp ? IntradaColor.onMarker : IntradaColor.inkSecondary)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.vertical, IntradaSpacing.cardCompact)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background { surface }
        .contentShape(Rectangle())
      }
      .buttonStyle(PressRebound())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(caption), \(name)")
      .accessibilityAddTraits(.isButton)
    }

    // The filled look has no catalogue primitive yet; the build gives cardSurface a fill.
    @ViewBuilder private var surface: some View {
      if timeUp {
        RoundedRectangle(cornerRadius: IntradaRadius.card).fill(marker)
      } else {
        Color.clear.cardSurface().cardShadow()
      }
    }
  }

  // ── The Focus Player's bottom area, with fixture data ──

  struct MoveOnCardSketch: View {
    enum Moment { case startOfKey, timeUp, lastKey }

    var moment: Moment = .startOfKey
    var highlighter: HighlighterColour = .butter

    private var caption: String {
      switch moment {
      case .startOfKey: "Next key"
      case .timeUp: "Time for the next key"
      case .lastKey: "Next item"
      }
    }

    private var name: String { moment == .lastKey ? "Hanon No. 1" : "G major" }
    private var playing: String { moment == .lastKey ? "D major" : "C major" }

    var body: some View {
      ZStack {
        RadialGradient.playerPaper.ignoresSafeArea()
        VStack(spacing: 0) {
          Spacer(minLength: IntradaSpacing.card)
          VStack(spacing: IntradaSpacing.controlGap) {
            TypeBadge(kind: .exercise)
            Text("Major scales")
              .font(IntradaFont.pageTitle)
              .foregroundStyle(IntradaColor.ink)
            Text(playing)
              .font(IntradaFont.segment)
              .foregroundStyle(IntradaColor.inkSecondary)
          }
          Spacer(minLength: IntradaSpacing.card)
          VStack(spacing: IntradaSpacing.card) {
            TransportButton(systemImage: "pause.fill", label: "Pause") {}
            MoveOnCard(caption: caption, name: name, timeUp: moment == .timeUp) {}
              .marker(highlighter)
          }
          .padding(.bottom, IntradaSpacing.card)
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.top, IntradaSpacing.card)
      }
    }
  }

  #Preview("Move on card") {
    MoveOnCardSketch(moment: .timeUp, highlighter: .sky)
  }
#endif
