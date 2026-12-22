import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// Pictures of the options for #3213, deleted with the sketch.
final class PlayerClockSketchSnapshotTests: SnapshotTestCase {
  func testNotesFold() { pictures(.notesFold) }
  func testOneRowOfButtons() { pictures(.oneRowOfButtons) }
  func testWordsScroll() { pictures(.wordsScroll) }

  func testNotesSheet() {
    assertSnapshot(of: host(PlayerNotesSketchSheet(active: .sketchFullest)), as: config)
  }

  func testRingPastAnHour() {
    assertFitted(
      PlayerRingSketch(elapsed: 3852, planned: 4500, overLabel: nil)
        .frame(maxWidth: .infinity)
        .padding(IntradaSpacing.section)
        .background(IntradaColor.paperTop))
  }

  /// iPhone SE, second and third generation: the shortest screen iOS 17 runs on.
  private var smallest: Snapshotting<UIViewController, UIImage> {
    let traits = UITraitCollection(displayScale: 2)
    return .image(
      on: ViewImageConfig(
        safeArea: .zero,
        size: CGSize(width: 375, height: 667), traits: traits),
      perceptualPrecision: 0.98, traits: traits)
  }

  /// The test simulator's own status bar is 54 points; an iPhone SE's is 20.
  private func onSmallest(_ view: some View) -> some View {
    view
      .padding(.top, 20)
      .ignoresSafeArea()
      .background(IntradaColor.paperTop.ignoresSafeArea())
  }

  private func pictures(_ layout: PlayerClockLayout, testName: String = #function) {
    func picture(_ view: some View, _ name: String, _ size: Snapshotting<UIViewController, UIImage>)
    {
      assertSnapshot(of: host(view), as: size, named: name, testName: testName)
    }
    picture(PlayerClockSketch.severalKeys(layout), "several-keys", config)
    picture(PlayerClockSketch.timeUp(layout), "time-is-up", config)
    picture(PlayerClockSketch.noKey(layout), "no-key", config)
    picture(PlayerClockSketch.metronome(layout), "metronome", config)
    picture(PlayerClockSketch.fullest(layout), "fullest", config)
    picture(onSmallest(PlayerClockSketch.fullest(layout)), "fullest-smallest-iphone", smallest)
  }
}
