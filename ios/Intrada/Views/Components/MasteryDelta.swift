import SharedTypes
import SwiftUI

/// A "was → now" mastery row on Progress; a fall is never painted as a win (#2551).
struct MasteryDelta: View {
  @HotReload private var hotReload
  let title: String
  var subtitle: String?
  let was: Int?
  let now: Int
  let direction: Direction
  let spoken: String
  // `ScoreChange` carries no item type — the leading dot defaults to the piece
  // accent; callers pass `.exercise` when they know it.
  var kind: ItemKind = .piece

  var body: some View {
    HStack(spacing: IntradaSpacing.cardCompact) {
      Circle()
        .fill(kind.accent)
        .frame(width: 8, height: 8)
      VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
        Text(title)
          .font(IntradaFont.bodyMedium)
          .foregroundStyle(IntradaColor.ink)
        if let subtitle {
          Text(subtitle)
            .font(IntradaFont.small)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
      Spacer(minLength: IntradaSpacing.controlGap)
      HStack(spacing: IntradaSpacing.xSmall) {
        if let was {
          Text("\(was)")
            .foregroundStyle(IntradaColor.inkSecondary)
          Image(systemName: "arrow.right")
            .iconSize(.inline)
            .foregroundStyle(IntradaColor.inkFaintIcon)
        }
        Text("\(now)")
          .foregroundStyle(direction == .up ? IntradaColor.success : IntradaColor.ink)
      }
      .font(IntradaFont.cardTitle)
    }
    .padding(.vertical, IntradaSpacing.cardCompact)
    .padding(.horizontal, IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardSurface()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }
}

/// The celebration beat on the session summary: "Clair de Lune moved up
/// 3 → 4", and the same banner at the top of Progress.
struct MasteryDeltaToast: View {
  @HotReload private var hotReload
  let title: String
  var subtitle: String?
  let was: Int
  let now: Int
  /// Fades and drops into place on appear: the summary only, Progress has its dial (#3214).
  var arrives: Bool = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.intradaMotionDisabled) private var motionDisabled
  @Environment(\.marker) private var marker
  @State private var shown = false

  var body: some View {
    HStack(spacing: IntradaSpacing.cardCompact) {
      Image(systemName: "sparkles")
        .iconSize(.inline)
        .foregroundStyle(IntradaColor.onMarker)
        .frame(width: 34, height: 34)
        .background(marker, in: Circle())
      VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
        Text(title)
          .font(IntradaFont.bodyMedium)
          .foregroundStyle(IntradaColor.celebrationInk)
        if let subtitle {
          Text(subtitle)
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.celebrationInk.opacity(IntradaOpacity.strong))
        }
      }
      Spacer(minLength: IntradaSpacing.controlGap)
      HStack(spacing: IntradaSpacing.segmentGap) {
        Text("\(was)")
          .foregroundStyle(IntradaColor.celebrationInk.opacity(IntradaOpacity.secondary))
        Image(systemName: "arrow.right")
          .iconSize(.inline)
          .foregroundStyle(marker)
        Text("\(now)")
      }
      .font(IntradaFont.title)
      .foregroundStyle(IntradaColor.celebrationInk)
    }
    .padding(.vertical, IntradaSpacing.cardCompact)
    .padding(.horizontal, IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(IntradaColor.celebrationBg)
    .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
    .opacity(reveal ? 1 : 0)
    .scaleEffect(reveal ? 1 : 0.96)
    .offset(y: reveal ? 0 : -10)
    .onAppear {
      guard animates else { return }
      withAnimation(.easeOut(duration: 0.55)) { shown = true }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(title), mastery up from \(was) to \(now)")
  }

  private var animates: Bool {
    arrives && !reduceMotion && !motionDisabled && !UITestFlags.animationsDisabled
  }

  private var reveal: Bool { shown || !animates }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.cardCompact) {
        MasteryDelta(
          title: "Clair de Lune", subtitle: "D♭ major · 3 weeks ago → now",
          was: 3, now: 4, direction: .up,
          spoken: "Clair de Lune, D♭ major · 3 weeks ago → now, mastery up from 3 to 4",
          kind: .piece)
        MasteryDelta(
          title: "Hanon No. 1", subtitle: "first confidence",
          was: nil, now: 3, direction: .up, spoken: "Hanon No. 1, first confidence, mastery 3",
          kind: .exercise)
        MasteryDelta(
          title: "Arpeggios", was: 6, now: 4, direction: .down,
          spoken: "Arpeggios, mastery down from 6 to 4", kind: .exercise)
        MasteryDeltaToast(
          title: "Clair de Lune moved up", subtitle: "D♭ major mastery", was: 3, now: 4)
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
