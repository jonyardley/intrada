#if DEBUG
  import SharedTypes
  import SwiftUI

  // ── The card under pause that moves on (#3010, look B) ──

  struct MoveOnCard: View {
    let caption: String
    var name: String?
    var timeUp: Bool = false
    let action: () -> Void

    @Environment(\.marker) private var marker

    var body: some View {
      Button(action: action) {
        HStack(spacing: IntradaSpacing.cardCompact) {
          VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
            HStack(spacing: IntradaSpacing.small) {
              if timeUp {
                Circle()
                  .fill(IntradaColor.ink)
                  .frame(width: IntradaSpacing.small, height: IntradaSpacing.small)
              }
              Text(caption)
                .font(IntradaFont.label)
                .foregroundStyle(captionInk)
            }
            if let name {
              Text(name)
                .font(IntradaFont.cardTitle)
                .foregroundStyle(IntradaColor.ink)
            }
          }
          .multilineTextAlignment(.leading)
          Spacer(minLength: 0)
          Image(systemName: "chevron.right")
            .font(IntradaFont.bodyMedium)
            .foregroundStyle(IntradaColor.ink)
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.vertical, IntradaSpacing.cardCompact)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background { surface }
        .contentShape(Rectangle())
      }
      .buttonStyle(PressRebound())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(name.map { "\(caption), \($0)" } ?? caption)
      .accessibilityAddTraits(.isButton)
    }

    private var captionInk: Color {
      if timeUp { return IntradaColor.onMarker }
      return name == nil ? IntradaColor.ink : IntradaColor.inkSecondary
    }

    // HACK(#3010): the filled card is drawn here until the build gives cardSurface a fill.
    @ViewBuilder private var surface: some View {
      if timeUp {
        RoundedRectangle(cornerRadius: IntradaRadius.card).fill(marker).cardShadow()
      } else {
        Color.clear.cardSurface().cardShadow()
      }
    }
  }

  // ── A copy of the Focus Player with the card in place of the move on line ──

  struct MoveOnCardSketch: View {
    struct Card {
      let caption: String
      var name: String?
      var timeUp = false
    }

    let active: ActiveSessionView
    let card: Card
    var highlighter: HighlighterColour = .butter

    private let now = ActiveSessionView.previewReferenceDate

    var body: some View {
      ZStack {
        RadialGradient.playerPaper.ignoresSafeArea()
        VStack(spacing: 0) {
          SessionOrientationBand(
            session: SessionClock.sessionReading(
              startedAt: active.startedAt, endsAt: active.endsAt, at: now),
            positionLabel: "Item \(active.currentPosition + 1) of \(active.totalItems)",
            types: active.entries.map(\.itemType),
            filled: Int(active.currentPosition) + 1,
            parts: KeyShareClock.fills(active, at: now),
            menu: {
              Image(systemName: "ellipsis")
                .iconSize(.control)
                .foregroundStyle(IntradaColor.inkSecondary)
                .frame(width: 28, height: 28)
            })
          Spacer(minLength: IntradaSpacing.card)
          centre
          ring.padding(.top, IntradaSpacing.section)
          ClickControl(
            bpm: 66, step: 2, band: 40...208, isRunning: false, unavailable: false,
            atSeededTempo: true, targetDisplay: active.currentItemTempoLine,
            targetSpoken: active.currentItemTempoLineSpoken,
            onToggle: {}, onStep: { _ in }, onDragChange: { _ in }
          )
          .padding(.top, IntradaSpacing.controlGap)
          Spacer(minLength: IntradaSpacing.card)
          VStack(spacing: IntradaSpacing.section) {
            TransportButton(systemImage: "pause.fill", label: "Pause") {}
            MoveOnCard(caption: card.caption, name: card.name, timeUp: card.timeUp) {}
              .marker(highlighter)
          }
          .padding(.bottom, IntradaSpacing.card)
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.top, IntradaSpacing.card)
      }
    }

    private var centre: some View {
      VStack(spacing: IntradaSpacing.controlGap) {
        TypeBadge(kind: active.currentItemType)
        Text(active.currentItemTitle)
          .font(IntradaFont.pageTitle)
          .foregroundStyle(IntradaColor.ink)
        HStack(spacing: IntradaSpacing.controlGap) {
          Text(active.currentKeyLabel ?? "")
            .font(IntradaFont.segment)
            .foregroundStyle(IntradaColor.ink)
          Image(systemName: "chevron.down")
            .font(IntradaFont.small.weight(.semibold))
            .foregroundStyle(IntradaColor.inkSecondary)
        }
        .padding(.horizontal, IntradaSpacing.cardCompact)
        .frame(minHeight: 44)
        .background(IntradaColor.cardFill, in: Capsule())
        .overlay(Capsule().stroke(IntradaColor.hairline, lineWidth: 1))
        .cardShadow()
        if let count = active.keyCountLabel {
          Text(count)
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
    }

    private var ring: some View {
      let start = SessionClock.parseRFC3339(active.currentItemStartedAt) ?? now
      let elapsed = Int(now.timeIntervalSince(start))
      let planned = Int(active.currentPlannedDurationSecs ?? 0)
      return ZStack {
        Circle().stroke(IntradaColor.track, lineWidth: 10)
        Circle()
          .trim(from: 0, to: planned > 0 ? min(Double(elapsed) / Double(planned), 1) : 0)
          .stroke(IntradaColor.ink, style: StrokeStyle(lineWidth: 10, lineCap: .round))
          .rotationEffect(.degrees(-90))
        VStack(spacing: IntradaSpacing.xSmall) {
          Text(SessionClock.clockDisplay(elapsed))
            .font(IntradaFont.timer(48))
            .monospacedDigit()
            .foregroundStyle(IntradaColor.ink)
          Text("of \(SessionClock.clockDisplay(planned))")
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
      .frame(width: 164, height: 164)
      .frame(width: 200, height: 200)
    }
  }

  // ── Fixtures: the player's key share sessions, moved on to the last key ──

  extension MoveOnCardSketch {
    /// D is playing after 3 full shares of C and G; the item started that much earlier.
    static func lastKey(shareSecs: UInt32, lastItem: Bool = false) -> ActiveSessionView {
      var active = ActiveSessionView.previewActiveKeyShares
      let now = ActiveSessionView.previewReferenceDate
      let open = now.timeIntervalSince(
        active.keyStartedAt.flatMap(SessionClock.parseRFC3339) ?? now)
      let itemStart = now.addingTimeInterval(-(open + Double(shareSecs * 2)))
      active.currentItemStartedAt = ISO8601DateFormatter().string(from: itemStart)
      active.currentPlannedDurationSecs = shareSecs * 3
      active.keyShares = active.keyShares.enumerated().map { index, share in
        KeyShareView(
          key: share.key, label: share.label, shareSecs: shareSecs,
          playedSecs: index < 2 ? UInt64(shareSecs) : 0, current: index == 2)
      }
      active.currentKey = active.keyShares[2].key
      active.currentKeyLabel = active.keyShares[2].label
      active.keyCountLabel = "Key 3 of 3"
      active.nextKeyShare = nil
      if lastItem {
        active.currentPosition = active.totalItems - 1
        active.nextItemTitle = nil
      }
      return active
    }
  }

  #Preview("Move on card") {
    MoveOnCardSketch(
      active: .previewActiveKeyShareUsed,
      card: .init(caption: "Time up", name: "G major", timeUp: true))
  }
#endif
