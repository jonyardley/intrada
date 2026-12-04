import XCTest

/// Item complete is a full-screen cover over the player (#3116).
@MainActor
final class ItemCompleteUITests: XCTestCase {
  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  private func openItemComplete() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data"]
    app.launch()
    app.startOneItemSession()
    app.control("player.advance", spoken: "Finish session", timeout: 10).tap()
    return app
  }

  /// The note box was reported to take no typing on a phone: the draft saved
  /// mid-typing must not cost the field its focus or its text.
  func testNoteBoxTakesTypingAcrossADraftSave() {
    let app = openItemComplete()
    let note = app.element("reflection.note")
    XCTAssertTrue(note.waitForExistence(timeout: 10), "item complete is up")
    note.tap()

    let typed = "Pedal clearer bar 12"
    XCTAssertEqual(typed.count, 20)
    var rest = Substring(typed)
    while !rest.isEmpty {
      note.typeText(String(rest.prefix(5)))
      rest = rest.dropFirst(5)
      Thread.sleep(forTimeInterval: 0.5)
    }

    XCTAssertEqual(note.value as? String, typed, "every character landed")
    XCTAssertEqual(
      note.value(forKey: "hasKeyboardFocus") as? Bool, true, "the field kept focus")

    app.keyboards.buttons["return"].firstMatch.tap()
    app.control("reflection.skip", spoken: "Skip").tap()
    app.discardSummary()
  }

  func testBackToItemReturnsToThePlayerWithItsTimerRunning() {
    let app = openItemComplete()
    app.control("reflection.back", spoken: "Back to item", timeout: 10).tap()

    XCTAssertTrue(
      app.element("player.advance").waitForExistence(timeout: 10), "the player is back")
    XCTAssertFalse(app.element("reflection.note").exists, "item complete is gone")

    let timer = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@", "This item")
    ).firstMatch
    XCTAssertTrue(timer.waitForExistence(timeout: 5), "the item timer")
    let before = timer.value as? String
    let deadline = Date().addingTimeInterval(6)
    while timer.value as? String == before, Date() < deadline {
      Thread.sleep(forTimeInterval: 0.5)
    }
    XCTAssertNotEqual(timer.value as? String, before, "the item timer is counting again")

    app.abandonSession()
  }
}
