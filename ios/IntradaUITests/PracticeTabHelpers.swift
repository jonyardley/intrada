import XCTest

/// A screen that follows a relaunch or a resume can take well past the usual waits
/// while another session loads the machine (#1923).
let contendedTimeout: TimeInterval = 30

extension XCUIApplication {
  /// Routines opens a blank builder, where Practice opens one already holding
  /// the plan a seeded library fills (#3007).
  @MainActor
  func openEmptyBuilder(file: StaticString = #filePath, line: UInt = #line) {
    tabBars.buttons["Routines"].tap()
    control("routines.empty.build", spoken: "Build a session", timeout: 10, file: file, line: line)
      .tap()
    XCTAssertTrue(
      element("builder.addItems").waitForExistence(timeout: 10), "the builder", file: file,
      line: line)
    XCTAssertFalse(element("builder.row").exists, "an empty builder", file: file, line: line)
  }

  /// Change opens the builder holding today's plan; its rows come out one by
  /// one, each through its card.
  @MainActor
  func emptyTodaysPlan(file: StaticString = #filePath, line: UInt = #line) {
    control(
      "practice.plan.change", spoken: "Change today's plan", timeout: 10, file: file, line: line
    ).tap()
    let planRows = descendants(matching: .any).matching(identifier: "builder.row")
    XCTAssertTrue(
      planRows.firstMatch.waitForExistence(timeout: 10), "the plan's rows in the builder",
      file: file, line: line)
    for _ in 0..<planRows.count where planRows.firstMatch.exists {
      let before = planRows.count
      planRows.firstMatch.staticTexts.firstMatch.tap()
      control(
        "entrySettings.remove", spoken: "Remove from this session", file: file, line: line
      ).tap()
      XCTAssertTrue(
        planRows.element(boundBy: before - 1).waitForNonExistence(timeout: 5), "a row removed",
        file: file, line: line)
    }
    XCTAssertFalse(planRows.firstMatch.exists, "an empty builder", file: file, line: line)
  }

  /// The shortest route to the focus player: one seeded library item in a
  /// session, started. Two suites drive it, so it lives here.
  @MainActor
  func startOneItemSession(file: StaticString = #filePath, line: UInt = #line) {
    tabBars.buttons["Practice"].tap()
    openEmptyBuilder(file: file, line: line)

    control("builder.addItems", spoken: "Add piece or exercise", file: file, line: line).tap()
    let notAdded = descendants(matching: .any).matching(
      NSPredicate(format: "identifier == %@ AND value == %@", "libraryPicker.row", "Not added"))
    XCTAssertTrue(
      notAdded.firstMatch.waitForExistence(timeout: 5), "Library cards in sheet", file: file,
      line: line)
    notAdded.firstMatch.tap()
    control("sheet.done", spoken: "Done", file: file, line: line).tap()

    control("builder.start", spoken: "Start session", file: file, line: line).tap()
  }

  /// Abandons the running session so the next test starts from a clean
  /// container: an in-progress session outlives the app in UserDefaults.
  @MainActor
  func abandonSession(file: StaticString = #filePath, line: UInt = #line) {
    endSessionEarly(file: file, line: line)
    discardSummary(file: file, line: line)
  }

  /// Same job for a session that reached the summary: only `SaveSession` and
  /// `DiscardSession` clear the in-progress blob, and reaching the summary
  /// clears nothing.
  @MainActor
  func discardSummary(file: StaticString = #filePath, line: UInt = #line) {
    control(
      "summary.discard", spoken: "Discard", timeout: contendedTimeout, file: file, line: line
    ).tap()
    let confirm = alerts.buttons["Discard"]
    XCTAssertTrue(
      confirm.waitForExistence(timeout: 5), "the discard confirmation", file: file, line: line)
    confirm.tap()
  }

  /// Saves a session that reached the summary, which is the only way to leave a
  /// card in Practice history for a test to open (#1371).
  @MainActor
  func saveSummary(file: StaticString = #filePath, line: UInt = #line) {
    control("summary.save", spoken: "Save session", timeout: 10, file: file, line: line).tap()
  }

  /// Ends a running session early, which lands on the summary.
  @MainActor
  func endSessionEarly(file: StaticString = #filePath, line: UInt = #line) {
    control(
      "player.options", spoken: "Session options", timeout: contendedTimeout, file: file,
      line: line
    ).tap()
    let end = buttons["End session early"]
    XCTAssertTrue(
      end.waitForExistence(timeout: 5), "End session early", file: file, line: line)
    end.tap()
    // Under load a tap that lands while the menu is still opening is dropped
    // and the menu stays up, so the summary never comes (#2269).
    if !end.waitForNonExistence(timeout: 3), end.isHittable { end.tap() }
  }
}
