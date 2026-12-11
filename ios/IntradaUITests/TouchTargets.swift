import XCTest

extension XCUIApplication {
  @MainActor
  func assertTouchTargets(
    _ identifiers: [String], minimum: CGFloat = 44,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    for identifier in identifiers {
      XCTAssertTrue(
        element(identifier).waitForExistence(timeout: 10), "\(identifier) is on screen",
        file: file, line: line)
      let hittable = descendants(matching: .any)
        .matching(identifier: identifier)
        .allElementsBoundByIndex
        .filter(\.isHittable)
      XCTAssertFalse(hittable.isEmpty, "\(identifier) is hittable", file: file, line: line)
      for element in hittable {
        let size = element.frame.size
        XCTAssertGreaterThanOrEqual(
          size.width, minimum, "\(identifier) width, \(element.frame)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(
          size.height, minimum, "\(identifier) height, \(element.frame)", file: file, line: line)
      }
    }
  }
}
