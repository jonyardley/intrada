import XCTest

/// Notes too long for the player fold to a line that opens them in full (#3213).
@MainActor
final class PlayerWordsUITests: XCTestCase {
  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  func testNotesThatDoNotFitOpenInFull() {
    let app = XCUIApplication()
    app.launchArguments = [
      "--seed-sample-data", "--disable-animations",
      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL",
    ]
    app.launch()

    app.tabBars.buttons["Library"].tap()
    app.control("library.add", spoken: "Add item", timeout: 10).tap()
    let title = app.element("itemForm.title")
    XCTAssertTrue(title.waitForExistence(timeout: 5), "the title field")
    title.tap()
    title.typeText("Aria\n")
    let notes = app.element("itemForm.notes")
    if !notes.isHittable { app.swipeUp() }
    notes.tap()
    notes.typeText(String(repeating: "Keep the left hand light. ", count: 14) + "The end.")
    app.control("itemForm.confirm", spoken: "Add").tap()
    XCTAssertTrue(
      app.element("itemForm.confirm").waitForNonExistence(timeout: 5), "the piece is saved")

    app.tabBars.buttons["Practice"].tap()
    app.openEmptyBuilder()
    app.control("builder.addItems", spoken: "Add piece or exercise").tap()
    let aria = app.row("libraryPicker.row", spokenContaining: "Aria")
    // Practised items lead the picker, so a new piece is built only once scrolled to.
    for _ in 0..<4 where !aria.isHittable { app.swipeUp() }
    XCTAssertTrue(aria.waitForExistence(timeout: 5), "the new piece in the picker")
    aria.tap()
    app.control("sheet.done", spoken: "Done").tap()
    app.control("builder.start", spoken: "Start session").tap()

    app.control("player.readNotes", spoken: "Notes", timeout: 10).tap()
    let whole = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "The end."))
    XCTAssertTrue(whole.firstMatch.waitForExistence(timeout: 5), "the notes in full")
    app.control("sheet.done", spoken: "Done").tap()
    XCTAssertTrue(whole.firstMatch.waitForNonExistence(timeout: 5), "Done closes the sheet")

    app.abandonSession()
  }
}
