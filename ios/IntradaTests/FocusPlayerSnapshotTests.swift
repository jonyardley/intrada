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

  // Nine minutes into a five minute plan: only "4 min over" under the strip (#3011).
  func testFocusPlayerShowsTheTimeOverUnderTheStrip() {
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

  // C 4:12 into a 5:00 share: its part of the strip fills, the count sits under
  // the chip and the card under pause names G (#3010).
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

  func testFocusPlayerOneKeyReadsAsText() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveOneKey))),
      as: config)
  }

  func testFocusPlayerKeyAndVariationChipsWithLastTime() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveKeysVariationsLastTime))),
      as: config)
  }

  func testFocusPlayerAwayOffer() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveAway))),
      as: config)
  }

  func testClickControlStates() {
    // Flat player paper, not the radial wash: the gradient is not what's under
    // test here and it is most of a reference's bytes (snapshot hygiene).
    let states = ZStack {
      IntradaColor.paperTop
      VStack(spacing: 32) {
        ClickControl(
          bpm: 66, step: 2, band: 40...208, isRunning: false, unavailable: false,
          atSeededTempo: true,
          targetDisplay: "Andante · ♩ = 66", targetSpoken: "Andante, 66 beats per minute",
          onToggle: {}, onStep: { _ in }, onDragChange: { _ in })
        ClickControl(
          bpm: 72, step: 2, band: 40...208, isRunning: true, unavailable: false,
          atSeededTempo: false,
          targetDisplay: "Andante · ♩ = 66", targetSpoken: "Andante, 66 beats per minute",
          onToggle: {}, onStep: { _ in }, onDragChange: { _ in })
        ClickControl(
          bpm: 96, step: 2, band: 40...208, isRunning: false, unavailable: false,
          atSeededTempo: true,
          targetDisplay: nil, targetSpoken: nil, onToggle: {}, onStep: { _ in },
          onDragChange: { _ in })
        ClickControl(
          bpm: 96, step: 2, band: 40...208, isRunning: false, unavailable: true,
          atSeededTempo: true,
          targetDisplay: nil, targetSpoken: nil, onToggle: {}, onStep: { _ in },
          onDragChange: { _ in })
      }
      .padding(.horizontal, IntradaSpacing.card)
    }
    assertSnapshot(of: host(states), as: config)
  }

  /// The lifted, tinted, neighbour-flanked state a finger drag on the BPM
  /// capsule produces (#1823). `initiallyDragging` stands in for the gesture,
  /// which a snapshot host can't drive.
  func testClickControlDraggingStates() {
    let states = ZStack {
      IntradaColor.paperTop
      VStack(spacing: 32) {
        ClickControl(
          bpm: 96, step: 2, band: 40...208, isRunning: false, unavailable: false,
          atSeededTempo: false,
          targetDisplay: nil, targetSpoken: nil, onToggle: {}, onStep: { _ in },
          onDragChange: { _ in }, initiallyDragging: true)
        ClickControl(
          bpm: 168, unit: 8, step: 2, band: 80...416, isRunning: true, unavailable: false,
          atSeededTempo: false,
          targetDisplay: nil, targetSpoken: nil, onToggle: {}, onStep: { _ in },
          onDragChange: { _ in }, initiallyDragging: true)
      }
      .padding(.horizontal, IntradaSpacing.card)
    }
    assertSnapshot(of: host(states), as: config)
  }

  func testClickBarLineStates() {
    let states = ZStack {
      IntradaColor.paperTop
      VStack(spacing: 24) {
        ClickBarLine(
          metre: Metre(beats: 4, unit: 4, groups: nil), sounding: 0b1111, currentBeat: 1,
          onTap: {})
        ClickBarLine(
          metre: Metre(beats: 4, unit: 4, groups: nil), sounding: 0b1000, currentBeat: 3,
          onTap: {})
        ClickBarLine(
          metre: Metre(beats: 7, unit: 8, groups: [3, 2, 2]), sounding: 0b0101001,
          currentBeat: 0, onTap: {})
        ClickBarLine(
          metre: Metre(beats: 12, unit: 8, groups: [2, 2, 2, 2, 2, 2]),
          sounding: 0b0101_0101_0101, currentBeat: 0, onTap: {})
        ClickControl(
          bpm: 168, unit: 8, step: 2, band: 80...416, isRunning: true, unavailable: false,
          atSeededTempo: true,
          targetDisplay: nil, targetSpoken: nil, onToggle: {}, onStep: { _ in },
          onDragChange: { _ in })
      }
      .padding(.horizontal, IntradaSpacing.card)
    }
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
      session: session, positionLabel: "Item 3 of 5",
      types: [.exercise, .exercise, .exercise, .piece, .exercise], filled: 3,
      menu: { Image(systemName: "ellipsis").frame(width: 28, height: 28) }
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

  // Past the length the clock reads time over and the session carries on (#2789).
  func testOrientationBandShowsTimeOver() {
    assertSnapshot(of: orientationBand(.remaining(-135)), as: .image(precision: 0.99))
  }

  func testFocusPlayerLastTimeOffer() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: Store(bridge: PreviewBridge(activeSession: .previewActiveLastTime))),
      as: config)
  }

  /// The variation chip, on the one screen where space is tightest (#1739).
  func testFocusPlayerWithVariations() {
    assertSnapshot(
      of: host(
        FocusPlayerScreen(referenceDate: ActiveSessionView.previewReferenceDate),
        store: .previewActiveVariations), as: config)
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
