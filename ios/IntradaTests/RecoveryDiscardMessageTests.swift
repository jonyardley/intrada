import Foundation
import Testing

@testable import Intrada

@MainActor
struct RecoveryDiscardMessageTests {
  private var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
  }

  private let now = ISO8601DateFormatter().date(from: "2026-05-30T15:00:00Z")!
  private let british = Locale(identifier: "en_GB")

  private func message(_ startedAt: String) -> String {
    RecoveryPromptCard.discardMessage(
      startedAt: startedAt, referenceDate: now, calendar: calendar, locale: british)
  }

  @Test("A session from earlier today names the time only")
  func today() {
    #expect(message("2026-05-30T09:02:00Z") == "What you played from 09:02 won't be saved.")
  }

  @Test("An older session names the date only")
  func older() {
    #expect(message("2026-05-28T09:02:00Z") == "What you played on 28 May 2026 won't be saved.")
  }

  @Test("A start time that cannot be read falls back to the plain line")
  func unparsableStart() {
    #expect(message("not a date") == "This practice won't be saved.")
  }
}
