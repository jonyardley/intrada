import XCTest

@testable import Intrada

final class SessionClockTests: XCTestCase {
  private let utc = TimeZone(identifier: "UTC")!

  /// 2026-06-05T14:30:00 UTC, the instant every fixture below shares.
  private var expected: Date {
    var components = DateComponents()
    (components.year, components.month, components.day) = (2026, 6, 5)
    (components.hour, components.minute, components.second) = (14, 30, 0)
    components.timeZone = utc
    return Calendar(identifier: .gregorian).date(from: components)!
  }

  private func assertSameSecond(_ date: Date?, _ message: String) {
    guard let date else { return XCTFail("parse returned nil — \(message)") }
    // Sub-second precision is truncated, so the instant lands within the second.
    XCTAssertLessThan(abs(date.timeIntervalSince(expected)), 1, message)
  }

  func testTheSheetsStopMomentHoldsTheTimerOverASnapshotsInstant() {
    let later = expected.addingTimeInterval(3600)
    assertSameSecond(
      SessionClock.heldAt(stoppedAt: "2026-06-05T14:30:00+00:00", reference: later), "the stop wins"
    )
  }

  func testWithNoSheetTheTimerHoldsOnlyForASnapshot() {
    XCTAssertNil(SessionClock.heldAt(stoppedAt: nil, reference: nil), "a live timer runs")
    XCTAssertEqual(SessionClock.heldAt(stoppedAt: nil, reference: expected), expected)
  }

  // The load-bearing case: chrono `to_rfc3339()` emits microsecond fractions
  // with a `+00:00` offset — exactly what ISO8601DateFormatter rejects (#846 class).
  func testParsesChronoMicrosecondOffsetForm() {
    assertSameSecond(
      SessionClock.parseRFC3339("2026-06-05T14:30:00.123456+00:00"), "microsecond + offset")
  }

  func testParsesNanosecondZuluForm() {
    assertSameSecond(
      SessionClock.parseRFC3339("2026-06-05T14:30:00.123456789Z"), "nanosecond + Z")
  }

  func testParsesMillisecondForm() {
    assertSameSecond(SessionClock.parseRFC3339("2026-06-05T14:30:00.123Z"), "millisecond")
  }

  func testParsesPlainNoFraction() {
    assertSameSecond(SessionClock.parseRFC3339("2026-06-05T14:30:00Z"), "no fraction")
  }

  func testRejectsGarbage() {
    XCTAssertNil(SessionClock.parseRFC3339("not a timestamp"))
  }

  // An event `now:` string must round-trip back through the parser.
  func testNowRoundTrips() {
    assertSameSecond(SessionClock.parseRFC3339(SessionClock.nowRFC3339(expected)), "now round-trip")
  }

  // ── The countdown (#2789) ──

  func testATimedSessionCountsDownToItsEnd() {
    let reading = SessionClock.sessionReading(
      startedAt: "2026-06-05T14:00:00Z", endsAt: "2026-06-05T14:30:00Z", at: expected)
    XCTAssertEqual(reading, .remaining(0))
    XCTAssertEqual(
      SessionClock.sessionReading(
        startedAt: "2026-06-05T14:00:00Z", endsAt: "2026-06-05T14:30:00Z",
        at: expected.addingTimeInterval(-1800)),
      .remaining(1800))
  }

  func testPastTheEndTheClockReadsTimeOver() {
    let reading = SessionClock.sessionReading(
      startedAt: "2026-06-05T14:00:00Z", endsAt: "2026-06-05T14:30:00Z",
      at: expected.addingTimeInterval(135))
    XCTAssertEqual(reading, .remaining(-135))
    XCTAssertEqual(reading?.display, "+02:15")
    XCTAssertEqual(reading?.spokenLabel, "Session over by")
    XCTAssertEqual(reading?.caption, "Session over")
    XCTAssertEqual(reading?.spokenValue, "02:15")
  }

  func testTimeLeftReadsAsAPlainClock() {
    let reading = SessionReading.remaining(1800)
    XCTAssertEqual(reading.display, "30:00")
    XCTAssertEqual(reading.spokenLabel, "Session time left")
    XCTAssertEqual(reading.caption, "Session left")
  }

  func testWithNoLengthTheClockCountsUpAsBefore() {
    let reading = SessionClock.sessionReading(
      startedAt: "2026-06-05T14:25:48Z", endsAt: nil, at: expected)
    XCTAssertEqual(reading, .elapsed(252))
    XCTAssertEqual(reading?.display, "04:12")
    XCTAssertEqual(reading?.spokenLabel, "Session so far")
    XCTAssertEqual(reading?.caption, "Session so far")
  }

  /// Whole minutes rounded down as the core counts item complete's figure: 5:59 on
  /// 5:00 reads nothing, 6:00 reads 1 (#3011).
  func testAnItemReadsOverInWholeMinutesAsTheCoreCountsThem() {
    let endsAt = "2026-12-03T09:20:00Z"
    XCTAssertNil(SessionClock.overMinutes(elapsed: 359, planned: 300, endsAt: endsAt))
    XCTAssertEqual(SessionClock.overMinutes(elapsed: 360, planned: 300, endsAt: endsAt), 1)
    XCTAssertEqual(SessionClock.overMinutes(elapsed: 540, planned: 300, endsAt: endsAt), 4)
    XCTAssertEqual(SessionClock.overMinutes(elapsed: 599, planned: 300, endsAt: endsAt), 4)
    XCTAssertNil(SessionClock.overMinutes(elapsed: 120, planned: 300, endsAt: endsAt))
    XCTAssertNil(SessionClock.overMinutes(elapsed: 5400, planned: nil, endsAt: endsAt))
  }

  /// No session length, no line: the plan says nothing changes there (#3011).
  func testAnItemReadsNothingOverWithoutASessionLength() {
    XCTAssertNil(SessionClock.overMinutes(elapsed: 540, planned: 300, endsAt: nil))
  }

  func testAnUnreadableEndShowsNoClock() {
    XCTAssertNil(
      SessionClock.sessionReading(startedAt: "2026-06-05T14:00:00Z", endsAt: "soon", at: expected))
  }
}
