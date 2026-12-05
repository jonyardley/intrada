import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// The welcome's three steps (#2117) and the Start here card (#2118).
final class FirstRunSnapshotTests: SnapshotTestCase {
  func testWelcome() {
    assertSnapshot(of: host(FirstRunScreen { _ in }), as: config)
  }

  /// A phone's width in the middle of the iPad, not stretched across it.
  func testWelcomeOnIPad() {
    assertSnapshot(of: host(FirstRunScreen { _ in }), as: splitConfig)
  }

  /// The group mid-rise with its swipe drawing, before the welcome builds (#2277).
  func testLaunchSplash() {
    assertSnapshot(of: host(FirstRunScreen(intro: .frozen(at: 3.0)) { _ in }), as: config)
  }

  /// The group nearly at the welcome's title, so the rise offset and the title's measured top show.
  func testLaunchSplashNearTitle() {
    assertSnapshot(of: host(FirstRunScreen(intro: .frozen(at: 3.2)) { _ in }), as: config)
  }

  /// The third string ringing under a non-default highlighter, dot still showing.
  func testLaunchSplashMidPluck() {
    assertSnapshot(
      of: host(
        FirstRunScreen(intro: .frozen(at: 1.2)) { _ in }.marker(.sky)), as: config)
  }

  /// The returning splash after the strum, with its swipe still drawing (#2278).
  func testReturningSplash() {
    assertSnapshot(
      of: host(ReturningSplashLayer(frame: .returning(at: 1.2, reduceMotion: false))), as: config)
  }

  func testProfileStep() {
    assertSnapshot(of: host(FirstRunScreen(step: .profile) { _ in }), as: config)
  }

  func testFirstPieceStep() {
    assertSnapshot(of: host(FirstRunScreen(step: .firstPiece) { _ in }), as: config)
  }

  func testPracticeScreenStartHere() {
    assertSnapshot(
      of: host(
        PracticeScreen(referenceDate: PracticeSessionView.previewReferenceDate),
        store: .previewStartHere), as: config)
  }
}
