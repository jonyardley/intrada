import Foundation
import SharedTypes
import Testing

@testable import Intrada

struct KeyShareClockTests {
  private let start = SessionClock.parseRFC3339("2026-06-16T10:00:00Z") ?? .distantPast

  private func active(played: [UInt64], current: Int, anchor: String?) -> ActiveSessionView {
    var active = ActiveSessionView.fixture()
    active.keyShares = played.enumerated().map { index, secs in
      KeyShareView(
        key: nil, label: "Key \(index)", shareSecs: 180, playedSecs: secs,
        current: index == current)
    }
    active.keyStartedAt = anchor
    return active
  }

  @Test func theOpenKeyFillsFromItsAnchorOnTopOfItsEarlierPlays() {
    let session = active(played: [180, 60, 0], current: 1, anchor: "2026-06-16T10:00:00Z")
    let fills = KeyShareClock.fills(session, at: start.addingTimeInterval(30))
    #expect(fills == [1, 0.5, 0])
  }

  @Test func withNoAnchorOnlyClosedPlaysCount() {
    let session = active(played: [90, 0, 0], current: 0, anchor: nil)
    #expect(KeyShareClock.fills(session, at: start.addingTimeInterval(600)) == [0.5, 0, 0])
    #expect(!KeyShareClock.currentUsed(session, at: start.addingTimeInterval(600)))
  }

  @Test func theShareIsUsedOnceItsSecondsRunOut() {
    let session = active(played: [0, 0, 0], current: 0, anchor: "2026-06-16T10:00:00Z")
    #expect(!KeyShareClock.currentUsed(session, at: start.addingTimeInterval(179)))
    #expect(KeyShareClock.currentUsed(session, at: start.addingTimeInterval(180)))
    #expect(KeyShareClock.fills(session, at: start.addingTimeInterval(400)) == [1, 0, 0])
  }

  @Test func noSharesFillNothing() {
    #expect(KeyShareClock.fills(.fixture(), at: start).isEmpty)
    #expect(!KeyShareClock.currentUsed(.fixture(), at: start))
  }
}
