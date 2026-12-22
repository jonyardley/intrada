import SharedTypes
import SwiftUI

/// The #962 crash-recovery prompt shown on the Practice tab when a
/// session-in-progress blob survives a relaunch.
struct RecoveryPromptCard: View {
  @HotReload private var hotReload
  @Environment(\.calendar) private var calendar
  @Environment(\.locale) private var locale

  let session: ActiveSession
  /// Injected for deterministic snapshots; production passes "now".
  var referenceDate: Date = AppClock.now
  let onResume: () -> Void
  let onDiscard: () -> Void

  @State private var confirmingDiscard = false

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SectionTitle("Session in progress")

      Text("Pick up where you left off?")
        .font(IntradaFont.cardTitle)
        .foregroundStyle(IntradaColor.ink)

      KeyText.text(meta, .secondary)
        .foregroundStyle(IntradaColor.inkSecondary)

      HStack(spacing: IntradaSpacing.controlGap) {
        Button(action: onResume) {
          Label("Resume", systemImage: "play.fill")
            .font(IntradaFont.bodyMedium)
            .frame(maxWidth: .infinity)
            .padding(.vertical, IntradaSpacing.cardCompact)
        }
        .buttonStyle(.borderedProminent)
        .tint(IntradaColor.accent)
        .accessibilityLabel("Resume the interrupted session")
        .accessibilityIdentifier("practice.resume")

        Button("Discard") { confirmingDiscard = true }
          .font(IntradaFont.bodyMedium)
          .foregroundStyle(IntradaColor.inkSecondary)
          .padding(.horizontal, IntradaSpacing.cardCompact)
          .accessibilityLabel("Discard the interrupted session")
          .accessibilityIdentifier("practice.discard")
      }
    }
    .padding(IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(IntradaColor.cardFill)
    .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
    .accessibilityElement(children: .contain)
    .alert("Discard this session?", isPresented: $confirmingDiscard) {
      Button("Discard", role: .destructive) {
        Haptic.warning.play()
        onDiscard()
      }
      Button("Keep", role: .cancel) {}
    } message: {
      Text(
        Self.discardMessage(
          startedAt: session.sessionStartedAt, referenceDate: referenceDate,
          calendar: calendar, locale: locale))
    }
  }

  private var meta: String {
    let position = min(Int(session.currentIndex) + 1, session.entries.count)
    let count = "\(position) of \(session.entries.count) items"
    guard let started = startedText else { return count }
    return "\(count) · started \(started)"
  }

  static func discardMessage(
    startedAt: String, referenceDate: Date, calendar: Calendar, locale: Locale
  ) -> String {
    guard let started = SessionClock.parseRFC3339(startedAt) else {
      return "This practice won't be saved."
    }
    let formatter = DateFormatter()
    let today = calendar.isDate(started, inSameDayAs: referenceDate)
    formatter.dateStyle = today ? .none : .medium
    formatter.timeStyle = today ? .short : .none
    formatter.calendar = calendar
    formatter.timeZone = calendar.timeZone
    formatter.locale = locale
    let when = formatter.string(from: started)
    return today
      ? "What you played from \(when) won't be saved."
      : "What you played on \(when) won't be saved."
  }

  private var startedText: String? {
    guard let started = SessionClock.parseRFC3339(session.sessionStartedAt) else { return nil }
    let formatter = DateFormatter()
    // An old blob saying just "9:02 AM" reads as today — show the date too.
    formatter.dateStyle = calendar.isDate(started, inSameDayAs: referenceDate) ? .none : .medium
    formatter.timeStyle = .short
    formatter.calendar = calendar
    formatter.timeZone = calendar.timeZone
    formatter.locale = locale
    return formatter.string(from: started)
  }
}
