import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// The score mark options for #3197, in order today, A, B, C: the three states, then the screen, then the screen at the largest text. Deleted with the sketch when the pick is built.
final class ScoreMarkSketchSnapshotTests: SnapshotTestCase {
  private func screenConfig(height: CGFloat) -> Snapshotting<UIViewController, UIImage> {
    let traits = UITraitCollection(displayScale: 2)
    return .image(
      on: ViewImageConfig(
        safeArea: .zero, size: CGSize(width: 390, height: height), traits: traits),
      perceptualPrecision: 0.98, traits: traits)
  }

  func testScoreMarkOptions() {
    for option in ScoreMarkOption.allCases {
      assertFitted(ScoreMarkSketchStates(option: option))
      assertSnapshot(
        of: host(ScoreMarkSketchScreen(option: option)), as: screenConfig(height: 900))
      assertSnapshot(
        of: host(ScoreMarkSketchScreen(option: option).dynamicTypeSize(.xxxLarge)),
        as: screenConfig(height: 1100))
    }
  }
}
