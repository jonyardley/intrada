import XCTest

/// Gate F (#3194): every identified, hittable control whose identifier starts
/// with `prefix` is at least 44 by 44 points, Apple's minimum tap area.
extension XCUIApplication {
  @MainActor
  func assertTouchTargets(
    prefix: String, expecting identifiers: [String], minimum: CGFloat = 44,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    for identifier in identifiers {
      XCTAssertTrue(
        element(identifier).waitForExistence(timeout: 10), "\(identifier) is on screen",
        file: file, line: line)
    }
    let controls = descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
      .allElementsBoundByIndex
      .filter(\.isHittable)
    XCTAssertGreaterThanOrEqual(controls.count, identifiers.count, file: file, line: line)
    for element in controls {
      let size = element.frame.size
      XCTAssertGreaterThanOrEqual(
        size.width, minimum, "\(element.identifier) width, \(element.frame)", file: file, line: line
      )
      XCTAssertGreaterThanOrEqual(
        size.height, minimum, "\(element.identifier) height, \(element.frame)", file: file,
        line: line)
    }
  }
}
