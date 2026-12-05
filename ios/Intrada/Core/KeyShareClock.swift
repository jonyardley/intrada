import Foundation
import SharedTypes

/// Ticks today's key shares from the core's anchor, as the item ring ticks
/// from `currentItemStartedAt` (#3010).
enum KeyShareClock {
  static func openSecs(_ active: ActiveSessionView, at date: Date) -> Double {
    guard let start = active.keyStartedAt.flatMap(SessionClock.parseRFC3339) else { return 0 }
    return max(0, date.timeIntervalSince(start))
  }

  static func fills(_ active: ActiveSessionView, at date: Date) -> [Double] {
    let open = openSecs(active, at: date)
    return active.keyShares.map { share in
      guard share.shareSecs > 0 else { return 0 }
      let secs = Double(share.playedSecs) + (share.current ? open : 0)
      return min(max(secs / Double(share.shareSecs), 0), 1)
    }
  }

  static func currentSecs(_ active: ActiveSessionView, at date: Date) -> Int? {
    guard let share = active.keyShares.first(where: \.current) else { return nil }
    return Int(Double(share.playedSecs) + openSecs(active, at: date))
  }

  static func currentUsed(_ active: ActiveSessionView, at date: Date) -> Bool {
    guard let share = active.keyShares.first(where: \.current), share.shareSecs > 0 else {
      return false
    }
    return Double(share.playedSecs) + openSecs(active, at: date) >= Double(share.shareSecs)
  }
}
