import XCTest

/// Finds a control by its `screen.control` identifier and asserts what VoiceOver
/// reads for it (#1950). Repeated rows share an identifier; their label picks one.
extension XCUIApplication {
  @MainActor
  @discardableResult
  func control(
    _ identifier: String, spoken label: String, timeout: TimeInterval = 5,
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let any = descendants(matching: .any).matching(identifier: identifier).firstMatch
    XCTAssertTrue(
      any.waitForExistence(timeout: timeout), "\(identifier) is on screen", file: file,
      line: line)
    let element = settledControl(identifier, or: any, file: file, line: line)
    XCTAssertEqual(
      element.label, label, "what VoiceOver reads for \(identifier)", file: file, line: line)
    return element
  }

  /// The control once it holds still: a tap 40 ms after a button appeared was
  /// lost (#3268). One that cannot be tapped yet gets a longer look, then passes:
  /// below the fold it never can, and `tap()` scrolls to it.
  @MainActor
  private func settledControl(
    _ identifier: String, or fallback: XCUIElement, file: StaticString, line: UInt
  ) -> XCUIElement {
    var element = tappable(identifier) ?? fallback
    var lastFrame = CGRect.null
    var stillLooks = 0
    let settled = waitUntil(timeout: 5) {
      guard element.exists else {
        element = tappable(identifier) ?? fallback
        return false
      }
      let frame = element.frame
      stillLooks = frame == lastFrame ? stillLooks + 1 : 0
      lastFrame = frame
      if element.isHittable { return stillLooks >= 1 }
      element = tappable(identifier) ?? fallback
      return stillLooks >= 4
    }
    XCTAssertTrue(settled, "\(identifier) holds still", file: file, line: line)
    return element
  }

  /// A toolbar item reports a wrapper around its button under the same
  /// identifier; the tap goes to the button.
  @MainActor
  private func tappable(_ identifier: String) -> XCUIElement? {
    let matches = buttons.matching(identifier: identifier).allElementsBoundByIndex
    return matches.first(where: \.isHittable) ?? matches.first
  }

  func row(_ identifier: String, spokenContaining text: String) -> XCUIElement {
    rows(identifier, spokenContaining: text).firstMatch
  }

  func rows(_ identifier: String, spokenContaining text: String) -> XCUIElementQuery {
    descendants(matching: .any).matching(
      NSPredicate(format: "identifier == %@ AND label CONTAINS %@", identifier, text))
  }

  func element(_ identifier: String) -> XCUIElement {
    descendants(matching: .any).matching(identifier: identifier).firstMatch
  }
}
