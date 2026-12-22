import Foundation

#if DEBUG
  import notify
  import os
#endif

/// The app's time: the real time, plus whatever a tester has jumped it forward
/// in a Debug build (#3128). Animation and the click stay on real time.
enum AppClock {
  static var now: Date { appTime(atReal: Date()) }

  static func appTime(atReal date: Date) -> Date { date.addingTimeInterval(offset) }

  /// Where a real-time schedule starts for something stamped in app time: a
  /// stamp made after a jump lies ahead of the real clock, and a `TimelineView`
  /// started there would sit still until real time caught up.
  static func realTime(atApp date: Date) -> Date { date.addingTimeInterval(-offset) }

  #if DEBUG
    static let jumpNotification = "com.intrada.native.clock-jump"
    private static let longestJump: UInt64 = 24 * 60 * 60
    private static let jumped = OSAllocatedUnfairLock(initialState: TimeInterval(0))

    private static var offset: TimeInterval { jumped.withLock { $0 } }

    /// The seconds to jump arrive as the Darwin notification's state, sent by
    /// `just ios-clock-jump`.
    @discardableResult
    static func listenForJumps(enabled: Bool = UITestFlags.clockJump) -> Int32? {
      guard enabled else { return nil }
      var registration = NOTIFY_TOKEN_INVALID
      notify_register_dispatch(jumpNotification, &registration, .main) { token in
        var state: UInt64 = 0
        notify_get_state(token, &state)
        guard (1...longestJump).contains(state) else { return }
        let seconds = TimeInterval(state)
        jumped.withLock { $0 += seconds }
      }
      return registration
    }

    /// For tests, which share one process: ends the listening and the jumps.
    static func stopListening(_ registration: Int32) {
      notify_cancel(registration)
      jumped.withLock { $0 = 0 }
    }
  #else
    private static let offset: TimeInterval = 0
  #endif
}
