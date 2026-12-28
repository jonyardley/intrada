import Testing

@testable import Intrada

@MainActor
struct StepperControlTests {
  private func stepper(_ score: Int, range: ClosedRange<Int> = 1...10) -> ScoreStepper {
    ScoreStepper(
      score: score, origin: .lastTime, range: range, accessibilityLabel: "Confidence for D major"
    ) { _ in }
  }

  @Test func minusStopsAtTheBottomOfTheRange() {
    #expect(!stepper(1).canLower)
    #expect(stepper(1).canRaise)
    #expect(stepper(1).stepped(by: -1) == 1)
  }

  @Test func plusStopsAtTheTopOfTheRange() {
    #expect(!stepper(10).canRaise)
    #expect(stepper(10).canLower)
    #expect(stepper(10).stepped(by: 1) == 10)
  }

  @Test func theRangeComesFromTheCaller() {
    #expect(!stepper(5, range: 1...5).canRaise)
    #expect(stepper(4, range: 1...5).stepped(by: 1) == 5)
  }

  @Test(arguments: [
    (ScoreStepper.Origin.lastTime, "5, last time"),
    (.today, "5, today"),
    (.suggested, "5, suggested"),
  ])
  func spokenValueSaysWhereTheScoreCameFrom(origin: ScoreStepper.Origin, spoken: String) {
    let stepper = ScoreStepper(
      score: 5, origin: origin, range: 1...10, accessibilityLabel: "Confidence for D major"
    ) { _ in }
    #expect(stepper.spokenValue == spoken)
  }

  private func length(_ minutes: Int) -> ScoreStepper {
    ScoreStepper(
      score: minutes, caption: .unit("minutes"), range: 5...120, step: 5,
      figure: IntradaFont.timer(32), typing: true,
      accessibilityLabel: "Session length", accessibilityValue: "\(minutes) minutes"
    ) { _ in }
  }

  @Test func aLengthStepsByTheCallersStepAndAddsWithoutSnapping() {
    #expect(length(20).stepped(by: 1) == 25)
    #expect(length(20).stepped(by: -1) == 15)
    #expect(length(17).stepped(by: 1) == 22)
  }

  @Test func aLengthStepStopsAtTheRangeEnds() {
    #expect(!length(5).canLower)
    #expect(length(7).stepped(by: -1) == 5)
    #expect(!length(120).canRaise)
    #expect(length(118).stepped(by: 1) == 120)
  }

  @Test func theCallersSpokenValueReplacesTheCaption() {
    #expect(length(20).spokenValue == "20 minutes")
    let unspoken = ScoreStepper(
      score: 20, caption: .unit("minutes"), range: 5...120, accessibilityLabel: "Session length"
    ) { _ in }
    #expect(unspoken.spokenValue == "20, minutes")
  }

  @Test(
    arguments: [
      ("17", 17),
      ("0", 5),
      ("3", 5),
      ("240", 120),
      (" 45 ", 45),
      ("", nil),
      ("abc", nil),
    ] as [(String, Int?)])
  func aTypedLengthIsClampedToTheRange(typed: String, expected: Int?) {
    #expect(length(20).typedValue(typed) == expected)
  }

  @MainActor private final class LengthCaller {
    var score: Int
    var sent: [Int] = []
    var lastSent: Int

    init(_ score: Int) {
      self.score = score
      lastSent = score
    }

    var stepper: ScoreStepper {
      ScoreStepper(
        score: score, caption: .unit("minutes"), range: 5...120, step: 5, typing: true,
        accessibilityLabel: "Session length"
      ) { [self] in
        sent.append($0)
        score = $0
      }
    }

    func type(_ keystrokes: [String]) {
      for keystroke in keystrokes {
        if let sent = stepper.draftChanged(keystroke, lastSent: lastSent) { lastSent = sent }
      }
    }
  }

  @Test func eachKeystrokeCommitsTheClampedLengthSoStartPlaysIt() {
    let caller = LengthCaller(20)

    caller.type(["4", "45", "", "20"])

    #expect(caller.sent == [5, 45, 20])
    #expect(caller.score == 20)
  }

  @Test func anEmptyEntryWhenTypingEndsPutsBackTheLengthBeforeTyping() {
    let caller = LengthCaller(20)

    caller.type(["2", ""])
    caller.stepper.typingEnded(draft: "", saved: 20, lastSent: caller.lastSent)

    #expect(caller.sent == [5, 20])
    #expect(caller.score == 20)
  }

  @Test func aTypedLengthWhenTypingEndsIsKept() {
    let caller = LengthCaller(20)

    caller.type(["4", "45"])
    caller.stepper.typingEnded(draft: "45", saved: 20, lastSent: caller.lastSent)

    #expect(caller.sent == [5, 45])
  }

  @Test func untouchedTypingEndsWithNoWrite() {
    let caller = LengthCaller(20)

    caller.stepper.typingEnded(draft: "", saved: 20, lastSent: caller.lastSent)

    #expect(caller.sent.isEmpty)
  }

  @Test(
    arguments: [
      ("17", 1, 22),
      ("", 1, 25),
      ("", -1, 15),
      ("118", 1, 120),
      ("3", -1, 5),
    ] as [(String, Int, Int)])
  func aRingTapWhileTypingStepsFromTheDraftOrTheNumberBeforeTyping(
    draft: String, steps: Int, expected: Int
  ) {
    #expect(length(5).stepped(by: steps, fromDraft: draft, saved: 20) == expected)
  }

  @Test func aHeldRingStepsFromItsLastStepAndStopsAtTheRangeEnd() {
    var held = 105
    var sent: [Int] = []
    while let next = length(105).heldStep(by: 1, from: held) {
      sent.append(next)
      held = next
    }
    #expect(sent == [110, 115, 120])
  }

  @Test func aHeldRingAtTheRangeEndSendsNothing() {
    #expect(length(5).heldStep(by: -1, from: 5) == nil)
    #expect(length(120).heldStep(by: 1, from: 120) == nil)
  }

  @Test func holdingWaitsAMomentThenSpeedsUp() {
    #expect(HoldRepeat.firstDelay > HoldRepeat.delay(afterSteps: 1))
    #expect(
      HoldRepeat.delay(afterSteps: 1) > HoldRepeat.delay(afterSteps: HoldRepeat.stepsBeforeFast))
    #expect(
      HoldRepeat.delay(afterSteps: HoldRepeat.stepsBeforeFast)
        == HoldRepeat.delay(afterSteps: HoldRepeat.stepsBeforeFast + 20))
  }

  @Test(arguments: [(1, "1 minute"), (25, "25 minutes")])
  func aSessionLengthIsSpokenInMinutes(minutes: Int, spoken: String) {
    #expect(SessionLengthControl.spokenMinutes(minutes) == spoken)
  }
}
