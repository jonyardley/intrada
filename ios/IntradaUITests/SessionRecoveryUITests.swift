import XCTest

/// Kill-and-relaunch drive of the #962 crash-recovery flow: a session started,
/// the process terminated, and the relaunch offering Resume — the one seam
/// (RootView launch wiring + real UserDefaults surviving the kill) that unit
/// and live-bridge tests cannot cover.
@MainActor
final class SessionRecoveryUITests: XCTestCase {
  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  func testKilledSessionOffersResumeOnRelaunch() {
    // Seeded first launch: build a one-item session and start practising.
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data", "--disable-animations"]
    app.launch()

    app.startOneItemSession()

    app.control("player.options", spoken: "Session options", timeout: 10)

    // Kill mid-session — the crash this feature exists for.
    app.terminate()

    // Relaunch WITHOUT seeding (a seeded launch skips recovery on purpose).
    let relaunch = XCUIApplication()
    relaunch.launchArguments = ["--disable-animations", "--skip-welcome"]
    relaunch.launch()

    relaunch.tabBars.buttons["Practice"].tap()
    relaunch.control("practice.resume", spoken: "Resume the interrupted session", timeout: 10)
      .tap()

    XCTAssertTrue(
      relaunch.element("player.options").waitForExistence(timeout: 10),
      "Resume reopens the focus player on the interrupted session")

    // Leave the container clean for the next test.
    relaunch.abandonSession()
  }

  func testDiscardOnRecoveryCardAsksFirst() {
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data", "--disable-animations"]
    app.launch()
    app.startOneItemSession()
    app.control("player.options", spoken: "Session options", timeout: 10)
    app.terminate()

    // An empty library, so the plan never comes from what an earlier test left (#3202).
    let relaunch = XCUIApplication()
    relaunch.launchArguments = ["--disable-animations", "--skip-welcome", "--empty-store"]
    relaunch.launch()
    relaunch.tabBars.buttons["Practice"].tap()

    relaunch.control("practice.resume", spoken: "Resume the interrupted session", timeout: 10)
    let addStep = relaunch.control("practice.startHere.next", spoken: "Add a piece or exercise")
    XCTAssertFalse(
      relaunch.element("practice.start").exists,
      "the first session's play button stays hidden while an interrupted session waits")
    addStep.tap()
    addPiece(relaunch)
    relaunch.control("practice.plan.change", spoken: "Change today's plan", timeout: 10)
    XCTAssertFalse(
      relaunch.element("practice.plan.start").exists,
      "Start stays hidden while an interrupted session waits")

    relaunch.control("practice.discard", spoken: "Discard the interrupted session").tap()
    XCTAssertTrue(
      relaunch.alerts["Discard this session?"].waitForExistence(timeout: 5),
      "Discard asks before clearing the saved session")
    relaunch.alerts.buttons["Keep"].tap()
    XCTAssertTrue(
      relaunch.control("practice.resume", spoken: "Resume the interrupted session")
        .waitForExistence(timeout: 5),
      "Keep leaves the recovery card")

    relaunch.control("practice.discard", spoken: "Discard the interrupted session").tap()
    let confirm = relaunch.alerts.buttons["Discard"]
    XCTAssertTrue(confirm.waitForExistence(timeout: 5), "the discard confirmation")
    confirm.tap()
    XCTAssertFalse(
      relaunch.descendants(matching: .any).matching(identifier: "practice.resume").firstMatch
        .waitForExistence(timeout: 2),
      "the recovery card goes once discarded")
    relaunch.control("practice.plan.start", spoken: "Start session", timeout: 5)

    relaunch.terminate()
    let again = XCUIApplication()
    again.launchArguments = ["--disable-animations", "--skip-welcome"]
    again.launch()
    again.tabBars.buttons["Practice"].tap()
    XCTAssertFalse(
      again.descendants(matching: .any).matching(identifier: "practice.resume").firstMatch
        .waitForExistence(timeout: 3),
      "the discarded session does not come back on the next launch")
  }

  func testStartAsksBeforeReplacingAnInterruptedSession() {
    let interruptedTitle = interruptOneItemSession()
    let app = relaunchWithOneNewPiece()

    app.control("practice.plan.change", spoken: "Change today's plan", timeout: 10).tap()
    app.control("builder.start", spoken: "Start session", timeout: 10).tap()
    let question = app.alerts["Start a new session?"]
    XCTAssertTrue(question.waitForExistence(timeout: 5), "Start asks while a session waits")
    question.buttons["Cancel"].tap()
    XCTAssertTrue(question.waitForNonExistence(timeout: 5), "Cancel closes the question")
    XCTAssertFalse(app.element("player.options").exists, "Cancel starts nothing")
    XCTAssertTrue(app.element("builder.row").exists, "Cancel keeps the plan")

    app.control("builder.start", spoken: "Start session").tap()
    XCTAssertTrue(question.waitForExistence(timeout: 5), "the interrupted session still waits")
    question.buttons["Resume last session"].tap()
    XCTAssertEqual(playerTitle(app), interruptedTitle, "Resume opens the interrupted session")

    app.abandonSession()
    app.control("practice.plan.start", spoken: "Start session", timeout: 10)
    XCTAssertFalse(app.element("builder.start").exists, "Resume leaves the builder behind")
  }

  func testStartNewSessionReplacesTheInterruptedOne() {
    let interruptedTitle = interruptOneItemSession()
    XCTAssertNotEqual(interruptedTitle, newPieceTitle)
    let app = relaunchWithOneNewPiece()

    app.control("practice.plan.change", spoken: "Change today's plan", timeout: 10).tap()
    app.control("builder.start", spoken: "Start session", timeout: 10).tap()
    let startNew = app.alerts["Start a new session?"].buttons["Start new session"]
    XCTAssertTrue(startNew.waitForExistence(timeout: 5), "Start asks while a session waits")
    startNew.tap()
    XCTAssertEqual(playerTitle(app), newPieceTitle, "Start new session plays the new one")

    app.terminate()
    let again = relaunchAndResume()
    XCTAssertEqual(playerTitle(again), newPieceTitle, "the next launch offers the new one")
    again.abandonSession()
  }

  /// The item-complete sheet's answers are in the saved copy, so a kill
  /// before Next brings the sheet back with them (#2137). Animations stay on:
  /// resume presents the player and the sheet in one pass.
  func testKilledSheetComesBackWithItsAnswers() {
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data"]
    app.launch()

    app.startOneItemSession()
    app.control("player.advance", spoken: "Finish session", timeout: 10).tap()

    let mark = app.element("reflection.mark")
    XCTAssertTrue(mark.waitForExistence(timeout: 10), "the item-complete sheet is up")
    // The score stepper is one element: minus leads, the number is central, plus trails.
    let offered = (mark.value as? String)?.components(separatedBy: ", ").first ?? ""
    mark.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.3)).tap()
    XCTAssertEqual(
      mark.value as? String, "\(offered), today", "a tap beside the number sets the same score")
    mark.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
    if mark.value as? String == "\(offered), today" {
      mark.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
    }
    let setMark = mark.value as? String
    XCTAssertNotEqual(setMark, "\(offered), today", "the nudge moved the score")

    // The tempo is one adjustable element; a drag up raises it.
    let tempo = app.element("reflection.tempo")
    let prefilled = tempo.value as? String
    let start = tempo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -40)))
    let setTempo = tempo.value as? String
    XCTAssertNotEqual(setTempo, prefilled, "a drag up moved the tempo")

    // Killed with no note typed, so only the mark's and the tempo's own sends can have saved them.
    app.terminate()
    let resumed = relaunchAndResume()

    let resumedMark = resumed.element("reflection.mark")
    XCTAssertTrue(resumedMark.waitForExistence(timeout: 10), "resume reopens the sheet")
    XCTAssertEqual(resumedMark.value as? String, setMark, "the mark survived the kill")
    XCTAssertEqual(
      resumed.element("reflection.tempo").value as? String, setTempo,
      "the tempo set by hand survived the kill")

    let note = resumed.element("reflection.note")
    note.tap()
    note.typeText("Pedal clearer in bar 12")
    XCUIDevice.shared.press(.home)
    resumed.terminate()
    let again = relaunchAndResume()

    XCTAssertTrue(again.element("reflection.mark").waitForExistence(timeout: 10))
    XCTAssertEqual(
      again.element("reflection.note").value as? String, "Pedal clearer in bar 12",
      "the note survived the kill")
    XCTAssertEqual(again.element("reflection.mark").value as? String, setMark)

    again.control("reflection.skip", spoken: "Skip").tap()
    again.discardSummary()
  }

  private let newPieceTitle = "Newly Added Piece"

  /// Seeded, since a seeded launch ignores whatever an earlier test left waiting.
  private func interruptOneItemSession() -> String {
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data", "--disable-animations"]
    app.launch()
    app.startOneItemSession()
    let title = playerTitle(app)
    app.terminate()
    return title
  }

  /// Animations stay on: the question closes as the player opens over it.
  private func relaunchWithOneNewPiece() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--skip-welcome", "--empty-store"]
    app.launch()
    app.tabBars.buttons["Practice"].tap()
    app.control("practice.startHere.next", spoken: "Add a piece or exercise", timeout: 10).tap()
    addPiece(app)
    return app
  }

  private func playerTitle(_ app: XCUIApplication) -> String {
    let title = app.element("player.itemTitle")
    XCTAssertTrue(title.waitForExistence(timeout: contendedTimeout), "the player's item")
    return title.label
  }

  private func addPiece(_ app: XCUIApplication) {
    let title = app.element("itemForm.title")
    XCTAssertTrue(title.waitForExistence(timeout: 5), "the add form")
    title.tap()
    title.typeText(newPieceTitle)
    app.control("itemForm.confirm", spoken: "Add").tap()
  }

  /// Relaunch without seeding, since a seeded launch skips recovery on purpose.
  private func relaunchAndResume() -> XCUIApplication {
    let relaunch = XCUIApplication()
    relaunch.launchArguments = ["--skip-welcome"]
    relaunch.launch()
    relaunch.tabBars.buttons["Practice"].tap()
    relaunch.control("practice.resume", spoken: "Resume the interrupted session", timeout: 10)
      .tap()
    return relaunch
  }
}
