import SharedTypes
import SwiftUI

/// Asked by every Start while an interrupted session waits: the new one is
/// saved over it (#3273).
private struct ReplaceWaitingSessionQuestion: ViewModifier {
  @Environment(Store.self) private var store
  @Environment(\.calendar) private var calendar
  @Environment(\.locale) private var locale

  @Binding var isPresented: Bool
  let startEvent: () -> Event

  func body(content: Content) -> some View {
    content.alert(
      "Start a new session?", isPresented: $isPresented, presenting: store.recoverableSession
    ) { _ in
      Button("Resume last session") { store.resumeRecoverableSession() }
      Button("Start new session", role: .destructive) {
        Haptic.warning.play()
        store.startReplacingRecoverableSession(startEvent())
      }
      Button("Cancel", role: .cancel) {}
    } message: { waiting in
      Text(
        RecoveryPromptCard.discardMessage(
          startedAt: waiting.sessionStartedAt, referenceDate: AppClock.now,
          calendar: calendar, locale: locale))
    }
  }
}

extension View {
  func asksBeforeReplacingWaitingSession(
    isPresented: Binding<Bool>, startingWith startEvent: @escaping () -> Event
  ) -> some View {
    modifier(ReplaceWaitingSessionQuestion(isPresented: isPresented, startEvent: startEvent))
  }
}
