import Foundation

/// RFC3339 ⇄ `Date` for the session player. The core emits timestamps via chrono
/// `to_rfc3339()` (micro/nanosecond fractional precision) and accepts any RFC3339
/// string for event `now:` fields. `ISO8601DateFormatter.withFractionalSeconds`
/// only parses millisecond precision and the plain option rejects any fraction at
/// all — so a 6–9 digit chrono fraction would parse to `nil`. Parsing here
/// normalizes an over-long fraction to milliseconds first.
enum SessionClock {
  /// RFC3339 string for an event `now:` argument (millisecond precision + `Z`).
  /// chrono's serde deserializer parses this on the core side.
  static func nowRFC3339(_ date: Date = Date()) -> String {
    fractionalFormatter().string(from: date)
  }

  /// Where the item's timer holds still: the core's stop moment while the
  /// reflection sheet is open (#2297), else a snapshot's fixed instant.
  static func heldAt(stoppedAt: String?, reference: Date?) -> Date? {
    stoppedAt.flatMap(parseRFC3339) ?? reference
  }

  /// Whole minutes, rounded down as the core counts the sheet's figure, so the
  /// player and item complete never show two numbers; nothing without a session
  /// length (#3011).
  static func overMinutes(elapsed: Int, planned: UInt32?, endsAt: String?) -> Int? {
    guard let planned, endsAt != nil else { return nil }
    let minutes = (elapsed - Int(planned)) / 60
    return minutes >= 1 ? minutes : nil
  }

  /// `MM:SS` (or `H:MM:SS` past an hour) for the live timers. Negative
  /// inputs clamp to zero.
  static func clockDisplay(_ seconds: Int) -> String {
    let total = max(0, seconds)
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let secs = total % 60
    return hours > 0
      ? String(format: "%d:%02d:%02d", hours, minutes, secs)
      : String(format: "%02d:%02d", minutes, secs)
  }

  /// The session clock at `date`: counting down to `endsAt` when today has a
  /// length, else counting up from `startedAt` (#2789). `nil` when the anchor
  /// it needs cannot be parsed.
  static func sessionReading(startedAt: String, endsAt: String?, at date: Date)
    -> SessionReading?
  {
    if let endsAt {
      return parseRFC3339(endsAt).map { .remaining(Int($0.timeIntervalSince(date))) }
    }
    return parseRFC3339(startedAt).map { .elapsed(Int(date.timeIntervalSince($0))) }
  }

  /// Parse a core-emitted RFC3339 timestamp, tolerant of chrono's >3-digit
  /// fractional seconds (which `ISO8601DateFormatter` otherwise rejects).
  static func parseRFC3339(_ string: String) -> Date? {
    let fractional = fractionalFormatter()
    if let date = fractional.date(from: string) { return date }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    if let date = plain.date(from: string) { return date }
    if let normalized = millisecondTruncated(string),
      let date = fractional.date(from: normalized)
    {
      return date
    }
    return nil
  }

  // A fresh instance per call: `ISO8601DateFormatter` isn't `Sendable`, so it
  // can't be a shared `static let` under Swift 6 strict concurrency. Creation is
  // cheap at our rate (one parse per timer tick).
  private static func fractionalFormatter() -> ISO8601DateFormatter {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
  }

  /// Truncate a fractional-second run longer than 3 digits to milliseconds so
  /// `ISO8601DateFormatter` accepts it (e.g. `.123456789` → `.123`). Returns
  /// `nil` when there's nothing to normalize.
  private static func millisecondTruncated(_ string: String) -> String? {
    guard let dot = string.firstIndex(of: ".") else { return nil }
    let fractionStart = string.index(after: dot)
    let fractionEnd =
      string[fractionStart...].firstIndex { !$0.isNumber } ?? string.endIndex
    let digits = string[fractionStart..<fractionEnd]
    guard digits.count > 3 else { return nil }
    return String(string[..<fractionStart]) + digits.prefix(3) + string[fractionEnd...]
  }
}

/// What the player's session clock shows: time so far with no length chosen,
/// else time left, which goes negative once the length has run out (#2789).
enum SessionReading: Equatable {
  case elapsed(Int)
  case remaining(Int)

  /// `30:00` counting down, `+02:15` once over, `04:12` counting up.
  var display: String {
    switch self {
    case .elapsed(let seconds): SessionClock.clockDisplay(seconds)
    case .remaining(let seconds) where seconds < 0: "+" + SessionClock.clockDisplay(-seconds)
    case .remaining(let seconds): SessionClock.clockDisplay(seconds)
    }
  }

  var caption: String {
    switch self {
    case .elapsed: "Session so far"
    case .remaining(let seconds) where seconds < 0: "Session over"
    case .remaining: "Session left"
    }
  }

  var spokenLabel: String {
    switch self {
    case .elapsed: "Session so far"
    case .remaining(let seconds) where seconds < 0: "Session over by"
    case .remaining: "Session time left"
    }
  }

  var spokenValue: String {
    switch self {
    case .elapsed(let seconds), .remaining(let seconds): SessionClock.clockDisplay(abs(seconds))
    }
  }
}
