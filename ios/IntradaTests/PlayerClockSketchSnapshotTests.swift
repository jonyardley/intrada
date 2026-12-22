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
      VStack(spacing: IntradaSpacing.section) {
        PlayerRingSketch(size: .large, elapsed: 3852, planned: 4500)
        PlayerRingSketch(size: .medium, elapsed: 3852, planned: 4500)
        PlayerRingSketch(size: .small, elapsed: 4332, planned: 3600, overLabel: "12 min over")
      }
      .frame(maxWidth: .infinity)
      .padding(IntradaSpacing.section)
      .background(IntradaColor.paperTop))
  }

  /// The test simulator puts its own 54 point status bar on every size, so these
  /// two phones carry their real margins by hand.
  private struct Phone {
    let name: String
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat

    /// Second and third generation: the shortest screen iOS 17 runs on.
    static let se = Phone(
      name: "iphone-se", size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
    static let mini = Phone(
      name: "iphone-13-mini", size: CGSize(width: 375, height: 812), top: 50, bottom: 34)
  }

  private func pictures(_ layout: PlayerClockLayout, testName: String = #function) {
    func usual(_ view: some View, _ state: String) {
      assertSnapshot(
        of: host(view), as: config, named: "\(state)-usual-iphone", testName: testName)
    }
    func on(_ phone: Phone, _ view: some View, _ state: String) {
      let framed =
        view
        .padding(.top, phone.top)
        .padding(.bottom, phone.bottom)
        .ignoresSafeArea()
        .background(IntradaColor.paperTop.ignoresSafeArea())
      let traits = UITraitCollection(displayScale: 2)
      assertSnapshot(
        of: host(framed),
        as: .image(
          on: ViewImageConfig(safeArea: .zero, size: phone.size, traits: traits),
          perceptualPrecision: 0.98, traits: traits),
        named: "\(state)-\(phone.name)", testName: testName)
    }
    usual(PlayerClockSketch.severalKeys(layout), "several-keys")
    usual(PlayerClockSketch.timeUp(layout), "time-is-up")
    usual(PlayerClockSketch.fullest(layout), "fullest")
    on(.mini, PlayerClockSketch.severalKeys(layout), "several-keys")
    on(.mini, PlayerClockSketch.fullest(layout), "fullest")
    on(.se, PlayerClockSketch.severalKeys(layout), "several-keys")
    on(.se, PlayerClockSketch.aimAndNotes(layout), "aim-and-notes")
    on(.se, PlayerClockSketch.fullest(layout), "fullest")
    on(.se, PlayerClockSketch.awayAnswered(layout), "fullest-away-answered")
  }
}
