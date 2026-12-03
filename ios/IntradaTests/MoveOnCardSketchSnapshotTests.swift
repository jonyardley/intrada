import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class MoveOnCardSketchSnapshotTests: SnapshotTestCase {
  private typealias Card = MoveOnCardSketch.Card

  private func shot(
    _ active: ActiveSessionView, _ card: Card, _ highlighter: HighlighterColour = .butter
  ) -> UIViewController {
    host(MoveOnCardSketch(active: active, card: card, highlighter: highlighter))
  }

  private let used = ActiveSessionView.previewActiveKeyShareUsed

  func testStartOfKey() {
    assertSnapshot(
      of: shot(.previewActiveKeyShares, Card(caption: "Next key", name: "G major")), as: config)
  }

  func testTimeForTheNextKey() {
    assertSnapshot(
      of: shot(used, Card(caption: "Time for the next key", name: "G major", timeUp: true)),
      as: config)
  }

  func testTimeUp() {
    assertSnapshot(
      of: shot(used, Card(caption: "Time up", name: "G major", timeUp: true)), as: config)
  }

  func testTimeUpSky() {
    assertSnapshot(
      of: shot(used, Card(caption: "Time up", name: "G major", timeUp: true), .sky), as: config)
  }

  func testLastKey() {
    assertSnapshot(
      of: shot(
        MoveOnCardSketch.lastKey(shareSecs: 300), Card(caption: "Next item", name: "Hanon No. 1")),
      as: config)
  }

  func testLastKeyTimeUp() {
    assertSnapshot(
      of: shot(
        MoveOnCardSketch.lastKey(shareSecs: 180),
        Card(caption: "Time up", name: "Hanon No. 1", timeUp: true)),
      as: config)
  }

  func testFinishSession() {
    assertSnapshot(
      of: shot(
        MoveOnCardSketch.lastKey(shareSecs: 300, lastItem: true), Card(caption: "Finish session")),
      as: config)
  }

  func testLongNameWraps() {
    assertSnapshot(
      of: shot(
        MoveOnCardSketch.lastKey(shareSecs: 300),
        Card(caption: "Next item", name: "Piano Sonata No. 16 in C major, first movement")),
      as: config)
  }

  func testLargestText() {
    assertSnapshot(
      of: shot(used, Card(caption: "Time for the next key", name: "G major", timeUp: true)),
      as: .image(
        on: .iPhone13, perceptualPrecision: 0.98,
        traits: UITraitCollection { traits in
          traits.displayScale = 2
          traits.preferredContentSizeCategory = .extraExtraExtraLarge
        }))
  }
}
