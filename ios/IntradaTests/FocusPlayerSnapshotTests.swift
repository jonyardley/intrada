import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class FocusPlayerSnapshotTests: SnapshotTestCase {
  func testFocusPlayerWithTarget() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: .previewActive), as: config)
  }

  // The stop sits 42 seconds in, far from the snapshot's fixed instant, so a ring
  // that ignored it would read differently (#2297).
  func testFocusPlayerHoldsTheItemTimerWhileTheSheetIsOpen() throws {
    var active = ActiveSessionView.previewActive
    let start = try XCTUnwrap(SessionClock.parseRFC3339(active.currentItemStartedAt))
    active.reflection = .fixture(
      stoppedAt: SessionClock.nowRFC3339(start.addingTimeInterval(42)),
      tempos: [.preview("entry-1-p1", tempo: 72)], elapsedSecs: 42)
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: active))), as: config)
  }

  // Nine minutes into a five minute plan: "4 min over" in the ring, below the time (#3213).
  func testFocusPlayerShowsTheTimeOverInTheRing() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveOver))),
      as: config)
  }

  // Paused 42 seconds in, far from the fixed instant: a ring or countdown that
  // ignored the pause would read differently (#1000).
  func testFocusPlayerPausedHoldsBothClocks() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActivePaused))),
      as: config)
  }

  func testFocusPlayerKeyChip() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeys))),
      as: config)
  }

  // C 4:12 into a 5:00 share: its part of the strip fills, the count sits in
  // the ring and the card under pause names G (#3010).
  func testFocusPlayerKeyShares() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeyShares))),
      as: config)
  }

  // Past C's 3:00 share the card fills and its caption changes, not just colour (#3010).
  func testFocusPlayerKeyShareUsed() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeyShareUsed))),
      as: config)
  }

  // Past the last key's share the card fills and names the next item (#3010).
  func testFocusPlayerLastKeyShareUsed() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveLastKeyShareUsed))),
      as: config)
  }

  // Thirteen keys is past the ring's split, so the player draws one ring for the key
  // being played; the three key test above draws the arcs (#3102).
  func testFocusPlayerThirteenKeysDrawOneRing() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveThirteenKeyShares))),
      as: config)
  }

  func testFocusPlayerOneKeyReadsAsText() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveOneKey))),
      as: config)
  }

  func testFocusPlayerKeyAndVariationChips() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate)
          .environment(\.showsVariations, true),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeysVariations))),
      as: config)
  }

  func testFocusPlayerAwayOffer() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveAway))),
      as: config)
  }

  // ── The words fold and the clock stays (#3213) ──

  /// Second and third generation: the shortest screen iOS 17 runs on. The test
  /// simulator adds its own status bar to any size, so the margin is set by hand.
  private func onSmallPhone(
    _ active: ActiveSessionView, text: DynamicTypeSize = .large, banner: String? = nil
  ) -> UIViewController {
    host(
      FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate)
        .safeAreaInset(edge: .top, spacing: 0) {
          if let banner { GlobalBanner(message: banner) }
        }
        .padding(.top, 20)
        .ignoresSafeArea()
        .background(IntradaColor.paperTop.ignoresSafeArea())
        .dynamicTypeSize(text),
      store: Store(bridge: PreviewBridge(activeSession: active)))
  }

  private var smallPhone: Snapshotting<UIViewController, UIImage> {
    let traits = UITraitCollection(displayScale: 1)
    return .image(
      on: ViewImageConfig(
        safeArea: .zero, size: CGSize(width: 375, height: 667), traits: traits),
      perceptualPrecision: 0.98, traits: traits)
  }

  private var fullest: ActiveSessionView {
    var active = ActiveSessionView.previewActiveKeyShares
    active.currentItemTitle = "Enclosures through ii V i in descending thirds"
    active.currentRelatedPieceTitle = "Autumn Leaves"
    active.currentItemIntention = "Even swing, no accents on the enclosure"
    active.currentItemNotes =
      "Keep the left hand light. Leave the pedal out until the last four bars."
    active.record.awayOffer = ActiveSessionView.previewActiveAway.record.awayOffer
    return active
  }

  func testFocusPlayerFullestOnTheSmallestPhone() {
    assertSnapshot(of: onSmallPhone(fullest), as: smallPhone)
  }

  func testFocusPlayerFullestAtLargestText() {
    assertSnapshot(of: onSmallPhone(fullest, text: .xxxLarge), as: smallPhone)
  }

  func testFocusPlayerKeepsTheCardOnScreenUnderABanner() {
    assertSnapshot(
      of: onSmallPhone(fullest, text: .xxxLarge, banner: AppBanner.storageMessage), as: smallPhone)
  }

  // The usual phone keeps its 206 point ring: a banner is not a shorter screen.
  func testFocusPlayerKeepsTheRingSizeUnderABanner() {
    let screen = FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate)
      .safeAreaInset(edge: .top, spacing: 0) { GlobalBanner(message: AppBanner.storageMessage) }
    assertSnapshot(
      of: host(screen, store: .previewActive),
      as: .image(
        on: .iPhone13, perceptualPrecision: 0.98, traits: .init(displayScale: 1)))
  }

  func testFocusPlayerLongestTitle() {
    var active = ActiveSessionView.previewActiveKeyShares
    active.currentItemTitle = String(
      String(repeating: "Enclosures through ii V i in descending thirds ", count: 11).prefix(500))
    assertSnapshot(of: onSmallPhone(active), as: smallPhone)
  }

  func testPlayerNotesSheet() {
    assertSnapshot(of: host(PlayerNotesSheet(text: PlayerItemText(fullest))), as: config)
  }

  func testTheHighlightLeavesTheKeyForTheCardWhenItsTimeIsUp() throws {
    XCTAssertEqual(try highlighted(.previewActiveKeyShares), .init(key: true, card: false))
    XCTAssertEqual(try highlighted(.previewActiveKeyShareUsed), .init(key: false, card: true))
  }

  private struct Highlight: Equatable {
    let key: Bool
    let card: Bool
  }

  /// Whether the highlighter fills anything above the ring, and anything below pause.
  private func highlighted(_ active: ActiveSessionView) throws -> Highlight {
    let screen = host(
      FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
      store: Store(bridge: PreviewBridge(activeSession: active)))
    var image = UIImage()
    config.snapshot(screen).run { image = $0 }
    let height = image.size.height
    return Highlight(
      key: try markerPixels(in: image, from: 0, to: height * 0.45) > 1_000,
      card: try markerPixels(in: image, from: height * 0.8, to: height) > 1_000)
  }

  private func markerPixels(in image: UIImage, from top: CGFloat, to bottom: CGFloat) throws -> Int
  {
    let width = Int(image.size.width)
    let height = Int(bottom - top)
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let context = try XCTUnwrap(
      CGContext(
        data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    UIGraphicsPushContext(context)
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    image.draw(at: CGPoint(x: 0, y: -top))
    UIGraphicsPopContext()
    let marker = (UIColor(IntradaColor.marker).cgColor.components ?? []).prefix(3)
      .map { Int(($0 * 255).rounded()) }
    return stride(from: 0, to: pixels.count, by: 4).filter { at in
      (0..<3).allSatisfy { abs(Int(pixels[at + $0]) - marker[$0]) <= 2 }
    }.count
  }

  // ── The metronome ──

  private func clickPill(
    bpm: Int, metre: Metre = Metre(beats: 4, unit: 4, groups: nil),
    band: ClosedRange<Int> = 40...208,
    running: Bool = false, unavailable: Bool = false, atSeed: Bool = true, marking: String? = nil,
    sounding: UInt16 = 0b1111, currentBeat: (() -> Int?)? = nil, dragging: Bool = false
  ) -> ClickControl {
    ClickControl(
      bpm: bpm, metre: metre, step: 2, band: band, isRunning: running, unavailable: unavailable,
      atSeededTempo: atSeed, marking: marking, sounding: sounding, currentBeat: currentBeat,
      onToggle: {}, onStep: { _ in }, onDragChange: { _ in }, initiallyDragging: dragging)
  }

  private func clickStates<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
    // Flat player paper, not the radial wash: the gradient is not what's under
    // test here and it is most of a reference's bytes (snapshot hygiene).
    ZStack {
      IntradaColor.paperTop
      VStack(spacing: 32) { content() }
        .padding(.horizontal, IntradaSpacing.card)
    }
  }

  // Stopped with a marking, running with the ring on the second beat, no marking
  // and unavailable: the four states of the one row (#1627).
  func testClickControlStates() {
    let states = clickStates {
      clickPill(bpm: 66, marking: "Andante")
      clickPill(bpm: 72, running: true, atSeed: false, currentBeat: { 1 })
      clickPill(bpm: 96)
      clickPill(bpm: 96, unavailable: true)
    }
    assertSnapshot(of: host(states), as: config)
  }

  /// The lifted, tinted state a finger drag on the pill produces (#1823).
  /// `initiallyDragging` stands in for the gesture, which a snapshot host can't drive.
  func testClickControlDraggingStates() {
    let states = clickStates {
      clickPill(bpm: 96, atSeed: false, dragging: true)
      clickPill(
        bpm: 168, metre: Metre(beats: 7, unit: 8, groups: [3, 2, 2]), band: 80...416,
        running: true, atSeed: false, sounding: 0b0101001, dragging: true)
    }
    assertSnapshot(of: host(states), as: config)
  }

  // A running quaver click counts in quavers, with a bar that has hollow beats.
  func testClickControlRunningQuaver() {
    let states = clickStates {
      clickPill(
        bpm: 168, metre: Metre(beats: 7, unit: 8, groups: [3, 2, 2]), band: 80...416,
        running: true, sounding: 0b0101001, currentBeat: { 0 })
    }
    assertSnapshot(of: host(states), as: config)
  }

  // 12/8 with the longest marking at the largest text: one line stopped and running.
  func testClickControlLongCase() {
    let twelveEight = Metre(beats: 12, unit: 8, groups: [3, 3, 3, 3])
    let states = clickStates {
      clickPill(
        bpm: 120, metre: twelveEight, band: 80...416, marking: "Allegro moderato",
        sounding: 0b0100_1001_0010)
      clickPill(
        bpm: 168, metre: twelveEight, band: 80...416, running: true,
        sounding: 0b0100_1001_0010, currentBeat: { 3 })
    }
    .dynamicTypeSize(.xxxLarge)
    assertSnapshot(of: host(states), as: config)
  }

  func testClickSheetIrregularMetre() throws {
    let store = Store(bridge: SnapshotStubBridge())
    let limits = try XCTUnwrap(store.viewModel?.limits)
    let sevenEight = Metre(beats: 7, unit: 8, groups: [3, 2, 2])
    var active = ActiveSessionView.previewActive
    active.clickSeedMetre = sevenEight
    active.clickSeedBpm = 168
    active.clickSeedPresets = limits.clickPresets(for: sevenEight)
    active.currentClickSounding = 0b1111111
    let click = ClickController()
    click.reseed(from: active, limits: limits)
    click.apply(.groupStarts)
    assertSnapshot(
      of: host(ClickSheet(click: click, bpm: 168, limits: limits), store: store), as: config)
  }

  // Every grouping of a twelve-beat bar reads on one line (#2490).
  func testClickSheetLongBar() throws {
    let store = Store(bridge: SnapshotStubBridge())
    let limits = try XCTUnwrap(store.viewModel?.limits)
    let twelveEight = Metre(beats: 12, unit: 8, groups: nil)
    var active = ActiveSessionView.previewActive
    active.clickSeedMetre = twelveEight
    active.clickSeedBpm = 168
    active.clickSeedPresets = limits.clickPresets(for: twelveEight)
    active.currentClickSounding = 0b1111_1111_1111
    let click = ClickController()
    click.reseed(from: active, limits: limits)
    assertSnapshot(
      of: host(ClickSheet(click: click, bpm: 168, limits: limits), store: store), as: config)
  }

  // Too narrow for one row, the groupings move to balanced rows of whole pills (#2490).
  func testGroupedPillsWrap() {
    let options: [[UInt8]?] = [nil, [3, 2, 2], [2, 3, 2], [2, 2, 3]]
    let pills = SegmentedPills(
      options: options, selection: .constant(nil),
      label: { $0.map { $0.map(String.init).joined(separator: " + ") } ?? "Not grouped" },
      layout: .wrappingTrack
    )
    .frame(width: 220)
    .padding(IntradaSpacing.card)
    .background(IntradaColor.paperTop)
    assertSnapshot(of: pills, as: .image(precision: 0.99, traits: .init(displayScale: 2)))
  }

  // A session past an hour, where the reading becomes `H:MM:SS` and outgrows the
  // orientation slot's minimum. Full-screen because the whole strip reflows.
  func testFocusPlayerLongSession() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: .previewActiveLongSession), as: config)
  }

  // Band-level rather than full-screen: what can regress is the slot clipping a
  // long clock, and a component reference costs a few KB against 300k+ for the
  // player's radial gradient (snapshot hygiene).
  private func orientationBand(_ session: SessionReading) -> some View {
    SessionOrientationBand(
      session: session, item: 12, types: (1...14).map { $0 == 4 ? .piece : .exercise },
      menu: { Image(systemName: "ellipsis").frame(width: 44, height: 44, alignment: .trailing) }
    )
    .frame(width: 342)
    .padding(IntradaSpacing.card)
    .background(IntradaColor.paperTop)
  }

  func testOrientationBandLongSession() {
    assertSnapshot(of: orientationBand(.elapsed(3732)), as: .image(precision: 0.99))
  }

  // A 30 minute session, a minute and a half in: the clock counts down (#2789).
  func testOrientationBandCountsDownTheSessionLength() {
    assertSnapshot(of: orientationBand(.remaining(1710)), as: .image(precision: 0.99))
  }

  // No session length set: the clock counts up from zero.
  func testOrientationBandCountsUpWithoutALength() {
    assertSnapshot(of: orientationBand(.elapsed(252)), as: .image(precision: 0.99))
  }

  // Past the length the clock reads time over and the session carries on (#2789).
  func testOrientationBandShowsTimeOver() {
    assertSnapshot(of: orientationBand(.remaining(-135)), as: .image(precision: 0.99))
  }

  // The largest allowed text with the widest position: both numbers stay whole.
  func testOrientationBandAtLargestText() {
    assertSnapshot(
      of: orientationBand(.elapsed(3732)).dynamicTypeSize(.xxxLarge),
      as: .image(precision: 0.99))
  }

  /// The variation chip, on the one screen where space is tightest (#1739).
  func testFocusPlayerWithVariations() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate)
          .environment(\.showsVariations, true),
        store: .previewActiveVariations), as: config)
  }

  func testFocusPlayerHidesVariations() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeysVariations))),
      as: config)
  }

  /// A variation played earlier this item, not just scored in a past session,
  /// reads "Played this session" rather than falling back to its score (#1784).
  func testVariationPickerSheet() {
    let active = ActiveSessionView.previewActiveVariations
    let sheet = VariationPickerSheet(
      itemTitle: LibraryItemView.previewExerciseWithVariations.title,
      currentVariations: active.currentVariations,
      currentVariationId: active.currentVariationIds.first,
      onPick: { _ in true })
    assertSnapshot(of: host(sheet), as: config)
  }
}
