import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// Pictures of the options for #3213, deleted with the sketch.
final class PlayerClockSketchSnapshotTests: SnapshotTestCase {
  func testNotesFold() { pictures(.notesFold) }
  func testOneRowOfButtons() { pictures(.oneRowOfButtons) }

  func testNotesSheet() {
    assertSnapshot(of: host(PlayerNotesSketchSheet(active: .sketchFullest)), as: config)
  }

  // ── The ring alone ──

  private struct Placement {
    let name: String
    let rise: CGFloat
  }

  private let placements = [
    Placement(name: "A  Digits on the middle", rise: PlayerClockRise.digitsOnMiddle),
    Placement(name: "B  Between the two", rise: PlayerClockRise.between),
    Placement(name: "C  Whole group on the middle", rise: PlayerClockRise.groupOnMiddle),
  ]

  private let sizes: [(name: String, file: String, size: PlayerClockSize)] = [
    ("usual iPhone", "usual-iphone", .large), ("iPhone 13 mini", "iphone-13-mini", .medium),
    ("iPhone SE", "iphone-se", .small),
  ]

  /// One picture per phone, three rings across.
  private func ringPicture(
    _ title: String, _ rings: [(label: String, ring: PlayerRingSketch)], named: String?,
    testName: String
  ) {
    let view = ZStack {
      IntradaColor.paperTop
      VStack(spacing: IntradaSpacing.section) {
        Text(title).font(IntradaFont.title)
        HStack(spacing: 0) {
          ForEach(rings, id: \.label) { item in
            VStack(spacing: IntradaSpacing.cardCompact) {
              Text(item.label).font(IntradaFont.segment)
              item.ring.frame(height: PlayerClockSize.large.ring)
            }
            .frame(width: 240)
          }
        }
      }
      .foregroundStyle(IntradaColor.ink)
    }
    .ignoresSafeArea()
    let traits = UITraitCollection(displayScale: 2)
    assertSnapshot(
      of: host(view),
      as: .image(
        on: ViewImageConfig(
          safeArea: .zero, size: CGSize(width: 760, height: 330), traits: traits),
        perceptualPrecision: 0.98, traits: traits), named: named, testName: testName)
  }

  private func placementPictures(
    _ title: String, elapsed: Int, planned: Int, over: String? = nil, testName: String = #function
  ) {
    for phone in sizes {
      ringPicture(
        "\(title), \(phone.name)",
        placements.map {
          (
            $0.name,
            PlayerRingSketch(
              size: phone.size, elapsed: elapsed, planned: planned, overLabel: over, rise: $0.rise)
          )
        }, named: phone.file, testName: testName)
    }
  }

  func testRingKeyLineAbove() {
    ringPicture(
      "Key line above, one line below",
      sizes.map {
        (
          $0.name,
          PlayerRingSketch(
            size: $0.size, fills: [0.84, 0, 0], elapsed: 252, planned: 300,
            countLabel: "Key 1 of 3")
        )
      }, named: "all-sizes", testName: #function)
  }

  func testRingOneLineBelow() {
    placementPictures("One line below", elapsed: 252, planned: 480)
  }

  func testRingOverTime() {
    placementPictures("Over time, said in the ring", elapsed: 740, planned: 480, over: "4 min over")
  }

  func testRingPastAnHourOverInRing() {
    placementPictures(
      "Past an hour, over time in the ring", elapsed: 4332, planned: 3600, over: "12 min over")
  }

  func testRingPastAnHourOverUnderStrip() {
    placementPictures("Past an hour, over time under the strip", elapsed: 4332, planned: 3600)
  }

  /// The second before the line first shows and the second it does.
  func testRingAsOverTimeStarts() {
    for phone in sizes {
      ringPicture(
        "As \"1 min over\" appears, placement B, \(phone.name)",
        [
          ("Before", PlayerRingSketch(size: phone.size, elapsed: 539, planned: 480)),
          (
            "After, said in the ring",
            PlayerRingSketch(
              size: phone.size, elapsed: 540, planned: 480, overLabel: "1 min over")
          ),
          (
            "After, said under the strip",
            PlayerRingSketch(size: phone.size, elapsed: 540, planned: 480)
          ),
        ], named: phone.file, testName: #function)
    }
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
    usual(PlayerClockSketch.noKeys(layout), "no-keys")
    usual(PlayerClockSketch.overTime(layout, over: .underStrip), "over-time")
    usual(PlayerClockSketch.overTime(layout, over: .inRing), "over-time-in-ring")
    usual(PlayerClockSketch.fullest(layout), "fullest")
    usual(PlayerClockSketch.fullest(layout, over: .inRing), "fullest-over-in-ring")
    on(.mini, PlayerClockSketch.severalKeys(layout), "several-keys")
    on(.mini, PlayerClockSketch.noKeys(layout), "no-keys")
    on(.mini, PlayerClockSketch.fullest(layout), "fullest")
    on(.mini, PlayerClockSketch.fullest(layout, over: .inRing), "fullest-over-in-ring")
    on(.se, PlayerClockSketch.severalKeys(layout), "several-keys")
    on(.se, PlayerClockSketch.noKeys(layout), "no-keys")
    on(.se, PlayerClockSketch.aimAndNotes(layout), "aim-and-notes")
    on(.se, PlayerClockSketch.fullest(layout), "fullest")
    on(.se, PlayerClockSketch.fullest(layout, over: .inRing), "fullest-over-in-ring")
    on(.se, PlayerClockSketch.awayAnswered(layout), "fullest-away-answered")
  }
}
