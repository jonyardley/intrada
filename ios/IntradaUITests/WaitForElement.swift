import XCTest

/// XCTest's own versions sleep a second before their first look, even with the
/// element already there, which was two fifths of a typical test (#3268). The
/// names match on purpose: this target's calls all come here, new ones included.
extension XCUIElement {
  @MainActor
  func waitForExistence(timeout: TimeInterval) -> Bool {
    waitUntil(timeout: timeout) { exists }
  }

  @MainActor
  func waitForNonExistence(timeout: TimeInterval) -> Bool {
    waitUntil(timeout: timeout) { !exists }
  }
}

/// Looks at once, then less and less often, so several simulators polling
/// together do not swamp the Mac.
@MainActor
func waitUntil(timeout: TimeInterval, _ isMet: () -> Bool) -> Bool {
  let deadline = Date().addingTimeInterval(timeout)
  var pause: TimeInterval = 0.1
  while !isMet() {
    let left = deadline.timeIntervalSinceNow
    guard left > 0 else { return false }
    RunLoop.current.run(until: Date().addingTimeInterval(min(pause, left)))
    pause = min(pause * 1.5, 1)
  }
  return true
}
