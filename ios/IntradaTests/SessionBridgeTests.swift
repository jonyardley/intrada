import IntradaCoreFFI
import SharedTypes
import XCTest
import notify

@testable import Intrada

@MainActor
final class SessionBridgeTests: XCTestCase {

  // ── Real bridge (Swift↔Rust bincode round-trip) ────────────────────────

  /// The builder's plan carries two lists across the bincode wire (#846,
  /// #2246); set and clear it through the live bridge.
  func testRealBridgeTheBuildersPlanDecodesOnWire() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: ["Slow"]))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    let slowId = try XCTUnwrap(try bridge.rendered().items.first?.variations.first?.id)

    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
    let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.first?.id)

    _ = try bridge.update(
      .session(.setEntryVariations(entryId: entryId, variationIds: [slowId])))
    XCTAssertNil(try bridge.rendered().error, "a plan must decode on the wire (#846)")
    XCTAssertEqual(
      try bridge.rendered().buildingSetlist?.entries.first?.plannedVariationIds, [slowId])
    _ = try bridge.update(
      .session(.setEntryVariations(entryId: entryId, variationIds: [])))
    XCTAssertEqual(
      try bridge.rendered().buildingSetlist?.entries.first?.plannedVariationIds, [],
      "clearing the plan round-trips")
  }

  /// A practice left open before the update is reported, not silently lost.
  func testRealBridgeARetiredPracticeIsReportedAsANotice() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(.session(.retiredSessionFound))

    let view = try bridge.rendered()
    XCTAssertNil(view.error)
    XCTAssertEqual(
      view.notice, "A practice left open before the update couldn't be picked up again.")
  }

  /// Two Strings side by side swap silently on a field-order mismatch (#846):
  /// the delete and its undo name the session and the instant (#2581).
  func testRealBridgeASessionDeleteAndItsUndoDecodeOnWire() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.loadSampleData)
    let before = try bridge.rendered().sessions.count

    let deleted = try bridge.update(
      .session(.deleteSaved(sessionId: "sample-session-3d", now: "2026-10-13T09:00:00Z")))
    let delete = try XCTUnwrap(
      deleted.compactMap { request -> (String, String)? in
        if case .persistence(.deleteSession(let id, let deletedAt)) = request.effect {
          return (id, deletedAt)
        }
        return nil
      }.first)
    XCTAssertEqual(delete.0, "sample-session-3d")
    XCTAssertEqual(delete.1, "2026-10-13T09:00:00Z")
    XCTAssertEqual(try bridge.rendered().sessions.count, before - 1)
    XCTAssertEqual(try bridge.view().undoDelete, "Session deleted")

    let restored = try bridge.update(.session(.undoDelete(now: "2026-10-13T09:00:05Z")))
    let restore = try XCTUnwrap(
      restored.compactMap { request -> (String, String)? in
        if case .persistence(.restoreSession(let id, let restoredAt)) = request.effect {
          return (id, restoredAt)
        }
        return nil
      }.first)
    XCTAssertEqual(restore.0, "sample-session-3d")
    XCTAssertEqual(restore.1, "2026-10-13T09:00:05Z")
    XCTAssertEqual(try bridge.rendered().sessions.count, before)
    XCTAssertNil(try bridge.view().undoDelete)
  }

  /// A closed undo banner leaves the delete standing (#2581).
  func testRealBridgeDismissingTheUndoEndsTheOffer() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.loadSampleData)
    _ = try bridge.update(
      .session(.deleteSaved(sessionId: "sample-session-3d", now: "2026-10-13T09:00:00Z")))
    XCTAssertEqual(try bridge.view().undoDelete, "Session deleted")

    _ = try bridge.update(.session(.dismissUndoDelete))
    XCTAssertNil(try bridge.view().undoDelete)

    let undone = try bridge.update(.session(.undoDelete(now: "2026-10-13T09:00:05Z")))
    XCTAssertFalse(
      undone.contains { request in
        if case .persistence = request.effect { return true }
        return false
      })
  }

  /// Three u32s side by side decode silently into each other's slots if Rust
  /// and Swift disagree on field order (#846, #2041).
  func testRealBridgeLimitsCarryThePlannedDurationBoundsAndDefault() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let limits = try bridge.rendered().limits
    XCTAssertEqual(limits.plannedDurationMinSecs, 60)
    XCTAssertEqual(limits.plannedDurationMaxSecs, 3600)
    XCTAssertEqual(limits.plannedDurationDefaultSecs, 360)
  }

  /// The two u8s after the planned-duration trio swap silently on a field-order mismatch (#846, #2042).
  func testRealBridgeLimitsCarryTheScoreBounds() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let limits = try bridge.rendered().limits
    XCTAssertEqual(limits.scoreMin, 1)
    XCTAssertEqual(limits.scoreMax, 10)
  }

  /// The click's band and bars end the limits and its seed ends the active
  /// session, so a field-order mismatch garbles both silently (#846, #2225).
  func testRealBridgeClickLimitsAndSeedDecode() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let limits = try bridge.rendered().limits
    XCTAssertEqual(limits.clickTempoStep, 2)
    XCTAssertEqual(limits.clickTempoDefault, 96)
    XCTAssertEqual(
      limits.clickTempoBands,
      [
        TempoBand(unit: 2, min: 20, max: 104), TempoBand(unit: 4, min: 40, max: 208),
        TempoBand(unit: 8, min: 80, max: 416),
      ])
    XCTAssertEqual(limits.clickMetrePresets.first, Metre(beats: 3, unit: 4, groups: nil))
    XCTAssertEqual(
      limits.clickBars.first { $0.beats == 7 && $0.groups == [3, 2, 2] },
      ClickBarOption(
        beats: 7, groups: [3, 2, 2],
        presets: [
          ClickPresetOption(preset: .everyBeat, sounding: 0b111_1111),
          ClickPresetOption(preset: .groupStarts, sounding: 0b010_1001),
          ClickPresetOption(preset: .downbeat, sounding: 1),
        ], opening: 0b111_1111))
    XCTAssertEqual(
      limits.clickBars.first { $0.beats == 3 && $0.groups == nil }?.opening, 0b111,
      "each bar carries the pattern it opens on")

    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Gigue", kind: .piece, composer: nil, key: nil,
            tempo: TempoInput(marking: nil, bpm: "240"), notes: nil, tags: [], photoId: nil,
            variationLabels: []))))
    let id = try XCTUnwrap(try bridge.rendered().items.first?.id)
    let fourEight = Metre(beats: 4, unit: 8, groups: [2, 2])
    _ = try bridge.update(.item(.setMetre(id: id, metre: fourEight)))
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: id)))
    _ = try bridge.update(.session(.startSession(now: "2026-10-02T09:00:00Z")))

    let active = try XCTUnwrap(try bridge.rendered().activeSession)
    XCTAssertEqual(active.clickSeedMetre, fourEight)
    XCTAssertEqual(active.clickSeedBpm, 240)
    XCTAssertTrue(active.clickSeedSoundsTarget)
    XCTAssertEqual(
      active.clickSeedPresets.map(\.sounding), [0b1111, 0b0101, 1],
      "a grouping the bars table does not list still gets its patterns")
    XCTAssertEqual(
      active.clickSeedOpening, 0b1111, "the item's own bar opens on the core's pattern too")
  }

  /// The saved defaults reach the click across the bincode wire; an optional
  /// u16 after an enum tag misdecodes on a field-order mismatch (#846, #1915).
  func testRealBridgePracticeDefaultsReachTheClick() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let saved = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 20, startWithWarmUp: false, itemMinutes: 15)
    let requests = try bridge.update(.practiceDefaults(.save(saved)))
    XCTAssertTrue(
      requests.contains {
        if case .app(.savePracticeDefaults(saved)) = $0.effect { return true } else { return false }
      }, "the save effect decodes with the saved value")
    XCTAssertEqual(try bridge.rendered().practiceDefaults, saved)

    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let id = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: id)))
    _ = try bridge.update(.session(.startSession(now: "2026-09-30T09:00:00Z")))

    let active = try XCTUnwrap(try bridge.rendered().activeSession)
    XCTAssertEqual(
      active.currentClickSounding, 0b1010, "2 and 4 in the 4/4 an item with no metre gets")
  }

  /// The version 2 bytes a v0.19.0 device holds cross the bridge and come
  /// back as the current save, keeping the click start and the session
  /// length and starting with a warm-up (#2791, #3006).
  func testRealBridgeAVersion2BlobIsCarriedIntoTheCurrentShape() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let version2: [UInt8] = [0x05, 0x01, 0x00, 0x00, 0x00, 0x01, 0x19, 0x00]
    let carried = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 25, startWithWarmUp: true, itemMinutes: 10)

    let requests = try bridge.update(.practiceDefaults(.carried(version: 2, bytes: version2)))

    XCTAssertTrue(
      requests.contains {
        if case .app(.savePracticeDefaults(carried)) = $0.effect {
          return true
        } else {
          return false
        }
      }, "the carry saves the new shape")
    XCTAssertEqual(try bridge.rendered().practiceDefaults, carried)
    XCTAssertNil(try bridge.rendered().error)
  }

  /// The version 4 bytes a device holds cross the bridge and come back as the
  /// current save, keeping the click, the length and the warm-up switch, with
  /// the default item time (#3111).
  func testRealBridgeAVersion4BlobIsCarriedIntoTheCurrentShape() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let version4: [UInt8] = [0x01, 0x00, 0x00, 0x00, 0x01, 0x19, 0x00, 0x00]
    let carried = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 25, startWithWarmUp: false, itemMinutes: 10)

    let requests = try bridge.update(.practiceDefaults(.carried(version: 4, bytes: version4)))

    XCTAssertTrue(
      requests.contains {
        if case .app(.savePracticeDefaults(carried)) = $0.effect {
          return true
        } else {
          return false
        }
      }, "the carry saves the new shape")
    XCTAssertEqual(try bridge.rendered().practiceDefaults, carried)
    XCTAssertNil(try bridge.rendered().error)
  }

  /// A current blob under the version 4 key reads as version 4 with bytes left
  /// over, so the core refuses it and saves nothing (#3111).
  func testRealBridgeAVersion4KeyHoldingLongerBytesSavesNothing() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let before = try bridge.rendered().practiceDefaults
    let current: [UInt8] = [0x01, 0x00, 0x00, 0x00, 0x01, 0x19, 0x00, 0x00, 0x01, 0x08, 0x00]

    let requests = try bridge.update(.practiceDefaults(.carried(version: 4, bytes: current)))

    XCTAssertFalse(
      requests.contains {
        if case .app(.savePracticeDefaults) = $0.effect { return true }
        return false
      }, "nothing is saved")
    XCTAssertEqual(try bridge.rendered().practiceDefaults, before)
  }

  /// The saved item time reaches the next added item across the bincode wire;
  /// a trailing optional u16 misdecodes on a field-order mismatch (#846, #3111).
  func testRealBridgeTheDefaultItemTimeReachesAnAddedItem() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let saved = PracticeDefaults(
      click: .everyBeat, sessionLengthMins: 30, startWithWarmUp: true, itemMinutes: 7)
    _ = try bridge.update(.practiceDefaults(.save(saved)))
    XCTAssertEqual(try bridge.rendered().practiceDefaults, saved)

    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let id = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: id)))

    let building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(building.entries.first?.plannedDurationSecs, 7 * 60)
  }

  /// An optional u16 after an enum tag misdecodes on a field-order mismatch (#846, #1736).
  func testRealBridgeSessionLengthReachesTheBuilder() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let saved = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 25, startWithWarmUp: true, itemMinutes: 10)
    _ = try bridge.update(.practiceDefaults(.save(saved)))
    XCTAssertEqual(try bridge.rendered().practiceDefaults, saved)
    XCTAssertEqual(try bridge.rendered().limits.sessionLengthDefaultMins, 30)

    _ = try bridge.update(.session(.startBuilding))
    var building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(building.lengthMins, 25)

    _ = try bridge.update(.session(.setSessionLength(lengthMins: 10)))
    building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(building.lengthMins, 10)
    XCTAssertEqual(try bridge.rendered().practiceDefaults.sessionLengthMins, 25)
  }

  /// Every session has a length: a save with none stores the default, and a
  /// new build opens at it (#3110).
  func testRealBridgeASaveWithNoLengthStoresTheDefault() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    XCTAssertEqual(try bridge.rendered().practiceDefaults.sessionLengthMins, 30)

    let off = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: nil, startWithWarmUp: true, itemMinutes: nil)
    let stored = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 30, startWithWarmUp: true, itemMinutes: 10)
    let requests = try bridge.update(.practiceDefaults(.save(off)))
    XCTAssertTrue(
      requests.contains {
        if case .app(.savePracticeDefaults(stored)) = $0.effect {
          return true
        } else {
          return false
        }
      }, "the save effect carries the default length")
    XCTAssertEqual(try bridge.rendered().practiceDefaults, stored)

    _ = try bridge.update(.session(.startBuilding))
    XCTAssertEqual(try XCTUnwrap(try bridge.rendered().buildingSetlist).lengthMins, 30)
  }

  /// The length-to-plan offer and event cross the bincode wire, and Start fits
  /// the rows to the length the clock counts (#846, #3112).
  func testRealBridgeSetLengthToPlanAndStartFitsTheRows() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    for title in ["Scales", "Sonata"] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .exercise, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    let ids = try bridge.rendered().items.map(\.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.setSessionLength(lengthMins: 60)))
    for (id, secs) in zip(ids, [UInt32(3600), 720]) {
      _ = try bridge.update(.session(.addToSetlist(itemId: id)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.last?.id)
      _ = try bridge.update(.session(.setEntryDuration(entryId: entryId, durationSecs: secs)))
    }
    var building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(building.fit?.offers, [.setLengthToPlan, .trimToFit])
    XCTAssertEqual(building.startTitle, "Start session \u{B7} 60 min")

    _ = try bridge.update(.session(.setLengthToPlan))
    building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(building.lengthMins, 72)
    XCTAssertEqual(building.fit?.state, FitState.exact)
    XCTAssertEqual(building.startTitle, "Start session \u{B7} 72 min")

    _ = try bridge.update(.session(.setSessionLength(lengthMins: 36)))
    _ = try bridge.update(.session(.startSession(now: "2026-10-02T09:00:00Z")))
    let rendered = try bridge.rendered()
    XCTAssertNil(rendered.error)
    XCTAssertEqual(rendered.activeSession?.currentPlannedDurationSecs, 30 * 60)
  }

  /// The fit view and its events cross the bincode wire (#846, #3009).
  func testRealBridgeTrimToFitBringsThePlanBackToTheLength() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    for title in ["Scales", "Sonata"] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .exercise, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    let ids = try bridge.rendered().items.map(\.id)
    XCTAssertEqual(ids.count, 2)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.setSessionLength(lengthMins: 60)))
    for (id, secs) in zip(ids, [UInt32(3600), 720]) {
      _ = try bridge.update(.session(.addToSetlist(itemId: id)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.last?.id)
      _ = try bridge.update(.session(.setEntryDuration(entryId: entryId, durationSecs: secs)))
    }

    let over = try XCTUnwrap(try bridge.rendered().buildingSetlist?.fit)
    XCTAssertEqual(
      over,
      FitView(
        usedMins: 72, lengthMins: 60, state: .over, summary: "72 of 60 min",
        offers: [.setLengthToPlan, .trimToFit], stateLine: "12 min over"))

    _ = try bridge.update(.session(.trimToFit))
    let fitted = try XCTUnwrap(try bridge.rendered().buildingSetlist?.fit)
    XCTAssertEqual(fitted.usedMins, 60)
    XCTAssertEqual(fitted.state, FitState.exact)
    XCTAssertEqual(fitted.stateLine, "Fits exactly")
    XCTAssertEqual(fitted.offers, [FitOffer]())

    let lastId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.last?.id)
    _ = try bridge.update(.session(.removeFromSetlist(entryId: lastId)))
    let dropped = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(dropped.entries.map(\.itemId), [ids[0]])
    XCTAssertEqual(dropped.fit?.usedMins, 50)
    XCTAssertEqual(dropped.fit?.stateLine, "10 min left")

    _ = try bridge.update(.session(.stretchToFit))
    XCTAssertEqual(try bridge.rendered().buildingSetlist?.fit?.usedMins, 60)

    _ = try bridge.update(.session(.setSessionLength(lengthMins: 80)))
    _ = try bridge.update(.session(.fillWithSuggestions(now: "2026-10-02T09:00:00Z")))
    let filled = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertEqual(filled.entries.map(\.itemId), ids)
    XCTAssertEqual(filled.fit?.usedMins, 70)
    XCTAssertNil(try bridge.rendered().error)
  }

  /// Scales five minutes planned, played for nine, in a fifteen minute session:
  /// the row and its switch cross the wire both ways, and the next item starts
  /// from its shorter time (#3011, #846).
  func testRealBridgeFinishOnTimeShortensTheRestAndSwitchesBack() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let titles = ["Scales", "Bach", "Clair de lune"]
    for title in titles {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .piece, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    let items = try bridge.rendered().items
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.setSessionLength(lengthMins: 15)))
    for title in titles {
      let id = try XCTUnwrap(items.first { $0.title == title }?.id)
      _ = try bridge.update(.session(.addToSetlist(itemId: id)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.last?.id)
      _ = try bridge.update(.session(.setEntryDuration(entryId: entryId, durationSecs: 300)))
    }
    _ = try bridge.update(.session(.startSession(now: "2026-12-03T09:00:00Z")))
    _ = try bridge.update(
      .session(.prepareReflection(now: "2026-12-03T09:09:00Z", reading: .silent)))

    let on = try XCTUnwrap(try bridge.rendered().activeSession?.reflection?.finishOnTime)
    XCTAssertEqual(
      on,
      FinishOnTimeView(
        on: true,
        detail: "4\u{a0}minutes over, so Bach and Clair de lune drop to 3\u{a0}minutes each."))

    let requests = try bridge.update(.session(.setFinishOnTime(on: false)))
    let saved = try XCTUnwrap(
      requests.lazy.compactMap { request -> ActiveSession? in
        if case .app(.saveSessionInProgress(let active)) = request.effect { return active }
        return nil
      }.first, "the switch is saved for crash recovery")
    XCTAssertFalse(saved.finishOnTime)
    let off: FinishOnTimeView? = try bridge.rendered().activeSession?.reflection?.finishOnTime
    XCTAssertEqual(off?.on, false)
    XCTAssertEqual(
      off?.detail, "Bach and Clair de lune keep 5\u{a0}minutes. You'll finish 4\u{a0}minutes late.")

    _ = try bridge.update(.session(.setFinishOnTime(on: true)))
    XCTAssertEqual(try bridge.rendered().activeSession?.reflection?.finishOnTime, on)

    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-12-03T09:09:00Z", nextItemStartedAt: "2026-12-03T09:09:00Z",
          reading: .silent)))
    let bach = try XCTUnwrap(try bridge.rendered().activeSession)
    XCTAssertEqual(bach.currentItemTitle, "Bach")
    XCTAssertEqual(bach.currentPlannedDurationSecs, 180)
    XCTAssertNil(bach.reflection)

    _ = try bridge.update(.session(.setFinishOnTime(on: false)))
    XCTAssertEqual(try bridge.rendered().activeSession?.currentPlannedDurationSecs, 300)
    XCTAssertNil(try bridge.rendered().error)
  }

  func testRealBridgeATimedSessionSendsItsEnd() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let id = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.setSessionLength(lengthMins: 30)))
    _ = try bridge.update(.session(.addToSetlist(itemId: id)))
    _ = try bridge.update(.session(.startSession(now: "2026-10-02T09:00:00Z")))

    let active = try XCTUnwrap(try bridge.rendered().activeSession)
    let start = try XCTUnwrap(SessionClock.parseRFC3339(active.startedAt))
    let end = try XCTUnwrap(active.endsAt.flatMap(SessionClock.parseRFC3339))
    XCTAssertEqual(end.timeIntervalSince(start), 1800)
  }

  /// Answers the session write the way the store does, so the core commits the
  /// practice, clears the recovery copy and closes the summary (#974).
  private func acknowledgeSave(_ bridge: RowsBridge, _ requests: [Request]) throws {
    let write = try XCTUnwrap(
      requests.first {
        if case .persistence(.saveSession) = $0.effect { return true } else { return false }
      },
      "saveSession sends the write to the store")
    _ = try bridge.resolve(write.id, persistenceOutput: .ack)
  }

  private func bridgeWithCompletedEntry() throws -> (RowsBridge, String, String) {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Arpeggios", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let ids = try bridge.rendered().items.map(\.id)
    XCTAssertEqual(ids.count, 2, "two distinct items: addToSetlist is idempotent by item id")

    _ = try bridge.update(.session(.startBuilding))
    for id in ids { _ = try bridge.update(.session(.addToSetlist(itemId: id))) }
    _ = try bridge.update(.session(.startSession(now: "2026-08-28T09:00:00Z")))
    // Advancing completes the first entry; tempo only lands on a completed one.
    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-08-28T09:10:00Z", nextItemStartedAt: "2026-08-28T09:10:00Z", reading: .silent))
    )

    let entries = try XCTUnwrap(try bridge.rendered().activeSession?.entries)
    XCTAssertEqual(
      entries.first?.status, .completed,
      "the negative test must be asserting against a real completed entry")
    let entry = try XCTUnwrap(entries.first)
    let playId = try XCTUnwrap(
      entry.plays.last?.id, "a completed entry records the stretch it was practised as")
    return (bridge, entry.id, playId)
  }

  /// Real-bridge wire pin for the manual path (#1499, #1761): a row set by hand
  /// to `♪ = 168` in 7/8 stores 84 crotchets, and never the pattern, which only
  /// a close writes.
  func testRealBridgeStoresAHandSetQuaverTempoAsCrotchets() throws {
    let (bridge, entryId, playId) = try bridgeWithCompletedEntry()
    let pattern = ClickState(
      metre: Metre(beats: 7, unit: 8, groups: [3, 2, 2]), sounding: 0b0101001)

    _ = try bridge.update(
      .session(
        .updateEntryTempo(
          entryId: entryId, playId: playId, tempo: 168, userSet: true, click: pattern)))

    let entry = try XCTUnwrap(
      try bridge.rendered().activeSession?.entries.first { $0.id == entryId })
    let play = try XCTUnwrap(entry.plays.last)
    XCTAssertEqual(play.achievedTempo, 84, "stored in crotchets, not quavers")
    XCTAssertNil(play.clickPattern, "a tempo set by hand never stores a pattern")
  }

  /// Real-bridge wire pin for the tempo evidence contract (#1420, #1761): the
  /// `userSet` flag has to cross the bincode wire intact and the
  /// core's ruling has to hold end to end. A wire break would let an
  /// unevidenced default through, and the trend would draw it as a measurement.
  func testRealBridgeRecordsATempoTheUserSetThemselves() throws {
    let (bridge, entryId, playId) = try bridgeWithCompletedEntry()

    _ = try bridge.update(
      .session(
        .updateEntryTempo(
          entryId: entryId, playId: playId, tempo: 132,
          userSet: true, click: nil)))

    let view = try bridge.rendered()
    XCTAssertNil(view.error, "the flag must decode on the wire (#846)")
    XCTAssertEqual(
      view.activeSession?.entries.first?.plays.last?.achievedTempo, 132,
      "a tempo the user set themselves is a measurement")
  }

  func testRealBridgeDoesNotRecordAnUntouchedPreFill() throws {
    let (bridge, entryId, playId) = try bridgeWithCompletedEntry()

    _ = try bridge.update(
      .session(
        .updateEntryTempo(
          entryId: entryId, playId: playId, tempo: 96,
          userSet: false, click: nil)))

    let view = try bridge.rendered()
    XCTAssertNil(view.error, "declining to record is a silent success, not an error")
    let play = try XCTUnwrap(
      view.activeSession?.entries.first?.plays.last,
      "the play the tempo was declined for is still on the entry")
    XCTAssertNil(
      play.achievedTempo,
      "a pre-fill nobody looked at leaves no point for the trend to draw")
  }

  /// Real-bridge wire pin for the sheet's draft (#2137, #846): the answers
  /// cross into the core, come back on the view, and survive the saved copy
  /// Swift writes and hands back on resume.
  func testRealBridgeSheetDraftSurvivesTheSavedCopy() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    for title in ["Scales", "Arpeggios"] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .exercise, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    _ = try bridge.update(.session(.startBuilding))
    for id in try bridge.rendered().items.map(\.id) {
      _ = try bridge.update(.session(.addToSetlist(itemId: id)))
    }
    _ = try bridge.update(.session(.startSession(now: "2026-09-27T09:00:00Z")))
    XCTAssertNil(try bridge.rendered().activeSession?.reflection, "no sheet before the stamp")

    let click = ClickState(metre: Metre(beats: 7, unit: 8, groups: [3, 2, 2]), sounding: 0b0101001)
    _ = try bridge.update(
      .session(
        .prepareReflection(
          now: "2026-09-27T09:05:00Z",
          reading: TempoReading(bpm: 168, clickSounding: true, click: click))))
    let playId = try XCTUnwrap(try bridge.rendered().activeSession?.entries.first?.plays.last?.id)
    let answers = ReflectionAnswers(
      marks: [DraftMark(playId: playId, score: 7)], note: "bar 12 rushed",
      tempos: [DraftTempo(playId: playId, tempo: 160, click: click)], ways: [],
      notes: [DraftNote(playId: playId, note: "lighter in G")])
    let requests = try bridge.update(.session(.updateReflectionDraft(answers: answers)))

    let open = try XCTUnwrap(try bridge.rendered().activeSession?.reflection)
    XCTAssertEqual(open.answers, answers)
    XCTAssertEqual(open.reading.click, click)
    XCTAssertEqual(
      SessionClock.parseRFC3339(open.stoppedAt), SessionClock.parseRFC3339("2026-09-27T09:05:00Z"),
      "the item's clock stops at the stamp (#2297)")
    XCTAssertEqual(open.elapsedSecs, 300, "the item's plays, summed in the core (#2352)")
    let saved = try XCTUnwrap(
      requests.lazy.compactMap { request -> ActiveSession? in
        if case .app(.saveSessionInProgress(let active)) = request.effect { return active }
        return nil
      }.first, "the draft is saved for crash recovery")

    let resumed = RowsBridge()
    _ = try resumed.update(.startApp)
    _ = try resumed.update(.session(.recoverSession(session: saved, now: "2026-09-27T12:00:00Z")))
    XCTAssertNil(try resumed.rendered().error)
    XCTAssertEqual(
      try resumed.rendered().activeSession?.reflection?.answers, answers,
      "the sheet reopens with what was written")
    let reopened = try XCTUnwrap(try resumed.rendered().activeSession)
    let stopped = try XCTUnwrap(
      reopened.reflection.flatMap { SessionClock.parseRFC3339($0.stoppedAt) })
    let itemStart = try XCTUnwrap(SessionClock.parseRFC3339(reopened.currentItemStartedAt))
    XCTAssertEqual(
      stopped.timeIntervalSince(itemStart), 300, "a resume keeps the item stopped at its stamp")
    XCTAssertEqual(reopened.reflection?.elapsedSecs, 300)
  }

  /// "Practise this" (#1034): StartBuildingWith is a new bridge-crossing
  /// write, round-trip it through the real bincode bridge (#846).
  func testRealBridgePractiseThisSeedsBuilder() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Hanon No. 1", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)

    _ = try bridge.update(.session(.startBuildingWith(itemId: itemId)))
    let vm = try bridge.rendered()
    XCTAssertNotNil(vm.buildingSetlist, "startBuildingWith should open a seeded setlist")
    XCTAssertEqual(vm.buildingSetlist?.entries.count, 1)
    XCTAssertEqual(vm.buildingSetlist?.entries.first?.itemId, itemId)
    XCTAssertNil(vm.error)
  }

  /// The plan from time (#3007): a typed length, an optional warm-up row and
  /// the rows cross as one nested view, and the start and edit events carry a
  /// timestamp (#846). A warm-up and one priority fit 23 minutes; the second
  /// priority would make 30.
  func testRealBridgeThePlanFromTimeStartsAndEdits() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    for (title, kind) in [
      ("Arabesque", ItemKind.piece), ("Berceuse", .piece), ("Scales", .exercise),
    ] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: kind, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    for item in try bridge.rendered().items {
      let warmUp = item.title == "Scales"
      _ = try bridge.update(
        .item(
          .update(
            id: item.id,
            input: UpdateItem(
              title: item.title, kind: item.itemType, composer: nil, key: .keep,
              tempo: nil, notes: nil, tags: nil, priority: !warmUp, includeInWarmUp: warmUp))))
    }

    _ = try bridge.update(.session(.setPlanLength(lengthMins: 23)))
    let plan: PlanView = try XCTUnwrap(try bridge.rendered().suggestedPlan)
    XCTAssertEqual(plan.lengthMins, 23)
    XCTAssertEqual(plan.warmUp?.title, "Scales")
    XCTAssertEqual(plan.warmUp?.reason, "Exercise · warm-up")
    XCTAssertEqual(plan.warmUp?.kind, .exercise)
    XCTAssertEqual(plan.rows.map(\PlanRowView.title), ["Arabesque"])
    XCTAssertEqual(plan.rows.first?.reason, "Piece · a priority")
    XCTAssertEqual(plan.rows.first?.minutes, 10)
    XCTAssertEqual(plan.rows.first?.kind, .piece)
    XCTAssertTrue(plan.hasWarmUpItems)
    XCTAssertTrue(plan.warmUpEnabled)
    XCTAssertEqual(plan.totalMins, 20)
    XCTAssertEqual(plan.startTitle, "Start session · 23 min")

    _ = try bridge.update(.session(.editPlannedSession(now: SessionClock.nowRFC3339())))
    let building = try bridge.rendered()
    XCTAssertNil(building.error)
    XCTAssertNil(building.suggestedPlan, "a session is being built")
    XCTAssertEqual(building.buildingSetlist?.entries.map(\.itemTitle), ["Scales", "Arabesque"])
    XCTAssertEqual(building.buildingSetlist?.entries.map(\.plannedDurationSecs), [600, 600])

    _ = try bridge.update(.session(.cancelBuilding))
    _ = try bridge.update(.session(.startPlannedSession(now: SessionClock.nowRFC3339())))
    let vm = try bridge.rendered()
    XCTAssertNil(vm.error)
    XCTAssertEqual(vm.activeSession?.entries.map(\.itemTitle), ["Scales", "Arabesque"])
  }

  /// Today's keys (#3008): each plan row crosses with its keys, and a tick
  /// crosses back with a timestamp; Start opens on the ticked key (#846).
  func testRealBridgeTodaysKeysCrossTheWireAndOpenTheSession() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    let cMajor = Key(letter: .c, accidental: .natural, mode: .major)
    let gMajor = Key(letter: .g, accidental: .natural, mode: .major)
    _ = try bridge.update(.item(.updateKeys(id: itemId, keys: [cMajor, gMajor])))

    let row = try XCTUnwrap(try bridge.rendered().suggestedPlan?.rows.first)
    XCTAssertEqual(row.keys.map(\PlanKeyView.key), [cMajor, gMajor])
    XCTAssertEqual(row.keys.map(\.label), ["C major", "G major"])
    XCTAssertEqual(row.keys.map(\.ticked), [true, true])
    XCTAssertEqual(row.keys.map(\.suggested), [true, true])
    XCTAssertEqual(row.keys.map(\.score), [nil, nil])
    XCTAssertEqual(row.keys.map(\.lastPlayed), ["not practised yet", "not practised yet"])
    XCTAssertFalse(row.keysReason.isEmpty)

    _ = try bridge.update(
      .session(.setTodaysKeys(itemId: itemId, keys: [gMajor], now: SessionClock.nowRFC3339())))
    let ticked = try XCTUnwrap(try bridge.rendered().suggestedPlan?.rows.first)
    XCTAssertEqual(ticked.keys.map(\.ticked), [false, true])
    XCTAssertEqual(ticked.minutes, row.minutes)

    _ = try bridge.update(.session(.startPlannedSession(now: SessionClock.nowRFC3339())))
    let vm = try bridge.rendered()
    XCTAssertNil(vm.error)
    XCTAssertEqual(vm.activeSession?.entries.first?.plannedKey, gMajor)
  }

  /// Even key shares (#3010): today's keys reach the player as a share each,
  /// with the count, the open key's clock and the next key (#846).
  func testRealBridgeTodaysKeysShareTheItemInThePlayer() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    let cMajor = Key(letter: .c, accidental: .natural, mode: .major)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: cMajor,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    let gMajor = Key(letter: .g, accidental: .natural, mode: .major)
    let dMajor = Key(letter: .d, accidental: .natural, mode: .major)
    _ = try bridge.update(.item(.updateKeys(id: itemId, keys: [cMajor, gMajor, dMajor])))
    let minutes = try XCTUnwrap(try bridge.rendered().suggestedPlan?.rows.first?.minutes)
    _ = try bridge.update(.session(.setPlanLength(lengthMins: UInt16(minutes))))

    _ = try bridge.update(.session(.startPlannedSession(now: "2026-06-16T10:00:00Z")))
    let started = try XCTUnwrap(try bridge.rendered().activeSession)
    let share = UInt32(minutes) * 60 / 3
    XCTAssertEqual(started.keyShares.map(\KeyShareView.key), [nil, gMajor, dMajor])
    XCTAssertEqual(started.keyShares.map(\.label), ["C major", "G major", "D major"])
    XCTAssertEqual(started.keyShares.map(\.shareSecs), [share, share, share])
    XCTAssertEqual(started.keyShares.map(\.current), [true, false, false])
    XCTAssertEqual(started.keyCountLabel, "Key 1 of 3")
    XCTAssertEqual(started.keyStartedAt, "2026-06-16T10:00:00+00:00")
    XCTAssertEqual(started.nextKeyShare, 1)

    let entryId = try XCTUnwrap(started.entries.first?.id)
    _ = try bridge.update(
      .session(
        .switchPlay(
          entryId: entryId, key: gMajor, variationIds: [],
          now: "2026-06-16T10:03:00Z", reading: .silent)))
    let moved = try XCTUnwrap(try bridge.rendered().activeSession)
    XCTAssertEqual(moved.keyShares.map(\.playedSecs), [180, 0, 0])
    XCTAssertEqual(moved.keyCountLabel, "Key 2 of 3")
    XCTAssertEqual(moved.nextKeyShare, 2)
    XCTAssertTrue(moved.canGoBack)

    // Go back (#3066): the key before reopens with its earlier time, G keeps its own.
    _ = try bridge.update(.session(.goBack(now: "2026-06-16T10:03:05Z", reading: .silent)))
    let back = try XCTUnwrap(try bridge.rendered().activeSession)
    XCTAssertEqual(back.keyCountLabel, "Key 1 of 3")
    XCTAssertEqual(back.keyShares.map(\.playedSecs), [180, 5, 0])
    XCTAssertEqual(back.keyStartedAt, "2026-06-16T10:03:05+00:00")
    let resumed = try XCTUnwrap(SessionClock.parseRFC3339("2026-06-16T10:03:05Z"))
    XCTAssertEqual(KeyShareClock.currentSecs(back, at: resumed), 180)
    XCTAssertEqual(KeyShareClock.currentSecs(back, at: resumed.addingTimeInterval(6)), 186)
    XCTAssertFalse(back.canGoBack, "the first key of the only item")
  }

  /// An item's usual time crosses the wire as the starting time, then as what
  /// a saved play teaches it: 4 minutes from 10 reads 8 (#3005, #846).
  func testRealBridgeAnItemsUsualTimeLearnsFromASavedPlay() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let fresh = try XCTUnwrap(try bridge.rendered().items.first)
    XCTAssertEqual(fresh.usualMinutes, 10)
    XCTAssertFalse(fresh.usualMinutesFromHistory, "no play yet: the starting time")

    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: fresh.id)))
    _ = try bridge.update(.session(.startSession(now: "2026-06-16T10:00:00Z")))
    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-06-16T10:04:00Z", nextItemStartedAt: "2026-06-16T10:04:00Z", reading: .silent))
    )
    try acknowledgeSave(
      bridge, try bridge.update(.session(.saveSession(now: "2026-06-16T10:04:30Z"))))

    let view = try bridge.rendered()
    let learnt = try XCTUnwrap(view.items.first { $0.id == fresh.id })
    XCTAssertEqual(learnt.usualMinutes, 8, "(err=\(view.error ?? "nil"))")
    XCTAssertTrue(learnt.usualMinutesFromHistory)
  }

  /// A clock jump (#3128) reaches the saved play, and only once the launch flag
  /// has the app listening; one made over item complete leaves its figure alone.
  func testRealBridgeAClockJumpLengthensTheSavedPlay() throws {
    AppClock.listenForJumps(enabled: false)
    try postClockJump(seconds: 240)
    XCTAssertEqual(AppClock.now.timeIntervalSinceNow, 0, accuracy: 1, "no flag, no jump")
    let listening = try XCTUnwrap(AppClock.listenForJumps(enabled: true))
    defer { AppClock.stopListening(listening) }

    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
    _ = try bridge.update(.session(.startSession(now: SessionClock.nowRFC3339())))

    try postClockJump(seconds: 240)
    _ = try bridge.update(
      .session(.prepareReflection(now: SessionClock.nowRFC3339(), reading: .silent)))
    let held = try XCTUnwrap(try bridge.rendered().activeSession?.reflection)
    XCTAssertEqual(Double(held.elapsedSecs), 240, accuracy: 5)

    try postClockJump(seconds: 240)
    XCTAssertEqual(AppClock.now.timeIntervalSinceNow, 480, accuracy: 1)
    XCTAssertEqual(try bridge.rendered().activeSession?.reflection, held)
    let now = SessionClock.nowRFC3339()
    _ = try bridge.update(
      .session(.nextItem(now: now, nextItemStartedAt: now, reading: .silent)))
    try acknowledgeSave(
      bridge, try bridge.update(.session(.saveSession(now: SessionClock.nowRFC3339()))))

    let played = try XCTUnwrap(try bridge.rendered().sessions.first?.entries.first?.plays.first)
    XCTAssertEqual(played.seconds, held.elapsedSecs)
  }

  /// Returns once a listener on the main queue has had its turn.
  private func postClockJump(seconds: UInt64) throws {
    let delivered = expectation(description: "clock jump delivered")
    var token = NOTIFY_TOKEN_INVALID
    notify_register_dispatch(AppClock.jumpNotification, &token, .main) { _ in
      DispatchQueue.main.async { delivered.fulfill() }
    }
    defer { notify_cancel(token) }
    notify_set_state(token, seconds)
    notify_post(AppClock.jumpNotification)
    wait(for: [delivered], timeout: 5)
  }

  /// Real-bridge build→play→save lifecycle (#932): drives the actual bincode
  /// bridge through Building → Active → Summary → Idle, mirroring the
  /// SessionBuilder → FocusPlayer → Summary screens. A wire break surfaces here
  /// as a failed transition instead of the silent no-op the stub bridge would
  /// hide (#846).
  func testRealBridgeSessionFlowBuildPlaySave() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Etude", kind: .piece, composer: "Chopin", key: nil,
            tempo: nil, notes: "Watch the thumb crossing", tags: [], photoId: nil,
            variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)

    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
    let building = try bridge.rendered()
    XCTAssertNotNil(building.buildingSetlist, "startBuilding + add should open a setlist")
    XCTAssertEqual(building.buildingSetlist?.entries.count, 1)
    XCTAssertNil(building.activeSession)
    XCTAssertTrue(building.offersRecovery, "building a session holds nothing to lose")

    _ = try bridge.update(.session(.startSession(now: "2026-06-16T10:00:00Z")))
    let active = try bridge.rendered()
    XCTAssertNotNil(active.activeSession, "startSession should enter the player")
    XCTAssertNil(active.buildingSetlist, "the builder should close on start")
    XCTAssertNil(active.summary)
    XCTAssertFalse(active.offersRecovery, "a played session is never replaced by a recovered one")
    XCTAssertEqual(active.activeSession?.currentItemNotes, "Watch the thumb crossing")

    // Advancing past the last item is the only way a session finishes (#1761).
    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-06-16T10:20:00Z", nextItemStartedAt: "2026-06-16T10:20:00Z", reading: .silent))
    )
    let summary = try bridge.rendered()
    XCTAssertNotNil(summary.summary, "advancing past the last item should reach the summary")
    XCTAssertNil(summary.activeSession)
    XCTAssertFalse(summary.offersRecovery, "nor is a finished one still on screen")
    XCTAssertEqual(summary.summary?.completedCount, 1, "the one item played counts as done")

    // Optional-payload events crossing bincode (the absent-vs-present wire
    // hazard, #846): set then clear a score and the session notes.
    let entryId = try XCTUnwrap(summary.summary?.entries.first?.id)
    let playId = try XCTUnwrap(summary.summary?.entries.first?.plays.last?.id)
    _ = try bridge.update(
      .session(.updateEntryScore(entryId: entryId, playId: playId, score: 4)))
    XCTAssertEqual(
      try bridge.rendered().summary?.entries.first?.plays.last?.score, 4,
      "score should round-trip")
    _ = try bridge.update(
      .session(.updateEntryScore(entryId: entryId, playId: playId, score: nil)))
    XCTAssertNil(
      try bridge.rendered().summary?.entries.first?.plays.last?.score,
      "clearing a score round-trips")
    // Per-entry notes: the hand-off reflection sheet's write, never previously
    // sent from Swift (#846). Round-trip set + clear through the live bridge.
    _ = try bridge.update(
      .session(.updateEntryNotes(entryId: entryId, notes: "RH evenness better at 96")))
    XCTAssertEqual(
      try bridge.rendered().summary?.entries.first?.notes, "RH evenness better at 96",
      "the reflection sheet's per-entry note should round-trip")
    _ = try bridge.update(.session(.updateEntryNotes(entryId: entryId, notes: nil)))
    XCTAssertNil(
      try bridge.rendered().summary?.entries.first?.notes, "clearing an entry note round-trips")
    // Achieved tempo: the hand-off sheet's TempoDrag write, never previously
    // sent from Swift (#846). Round-trip set + clear through the live bridge.
    _ = try bridge.update(
      .session(
        .updateEntryTempo(
          entryId: entryId, playId: playId, tempo: 96,
          userSet: true, click: nil)))
    XCTAssertEqual(
      try bridge.rendered().summary?.entries.first?.plays.last?.achievedTempo, 96,
      "the tempo stepper's achieved tempo should round-trip")
    _ = try bridge.update(
      .session(
        .updateEntryTempo(
          entryId: entryId, playId: playId, tempo: nil,
          userSet: true, click: nil)))
    XCTAssertNil(
      try bridge.rendered().summary?.entries.first?.plays.last?.achievedTempo,
      "clearing an achieved tempo round-trips")
    _ = try bridge.update(.session(.updateSessionNotes(notes: "Felt good")))
    XCTAssertEqual(try bridge.rendered().summary?.notes, "Felt good", "notes should round-trip")
    _ = try bridge.update(.session(.updateSessionNotes(notes: nil)))
    XCTAssertNil(try bridge.rendered().summary?.notes, "clearing notes round-trips")

    let saveRequests = try bridge.update(.session(.saveSession(now: "2026-06-16T10:20:30Z")))
    XCTAssertNotNil(
      try bridge.rendered().summary,
      "the summary waits for the store to confirm the save (#974)")
    try acknowledgeSave(bridge, saveRequests)
    let saved = try bridge.rendered()
    XCTAssertNil(saved.summary, "saveSession clears the summary once the store has it")
    XCTAssertNil(saved.activeSession)
    XCTAssertNil(saved.error, "a clean save surfaces no error")
    // Two Strings side by side swap silently on a field-order mismatch (#846, #2053).
    let row = try XCTUnwrap(bridge.sessions.first)
    XCTAssertEqual(row.playedSummary, "Etude")
    XCTAssertEqual(row.dayLabel, "Tue 16 Jun")
    XCTAssertEqual(row.itemCountDisplay, "1 piece")

    // Crash recovery: RecoverSession (with its new `now` re-anchor field) has
    // never crossed the live bridge from Swift before (#846, #962). The stale
    // anchor must come back re-anchored to the `now` we send.
    let blobEntry = SetlistEntry(
      id: "re1",
      plan: PlannedItem(
        itemId: "i1", itemType: .exercise, intention: nil, durationSecs: nil,
        groupId: nil, variationIds: [], key: nil, keys: []),
      itemTitle: "Recovered Scales", position: 0, durationSecs: 0, status: .notAttempted,
      notes: nil, plays: [])
    let blob = ActiveSession(
      id: "recovered", entries: [blobEntry], currentIndex: 0,
      currentItemStartedAt: "2026-06-16T08:00:00Z", sessionStartedAt: "2026-06-16T08:00:00Z",
      reflection: nil, lengthMins: nil, finishOnTime: true)
    _ = try bridge.update(.session(.recoverSession(session: blob, now: "2026-06-16T11:00:00Z")))
    let recovered = try bridge.rendered()
    XCTAssertEqual(recovered.activeSession?.currentItemTitle, "Recovered Scales")
    XCTAssertEqual(
      recovered.activeSession?.currentItemStartedAt, "2026-06-16T11:00:00+00:00",
      "recovery must re-anchor the running item's timer to `now`")
  }

  /// Variations are library-wide (#2246): a label typed on one item reuses
  /// the row another item made, reordering keeps every id, and the edits
  /// cross the live bincode bridge (#846).
  func testRealBridgeVariationsAreSharedAcrossTheLibrary() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    for title in ["Shells", "Arpeggios"] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .exercise, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    }
    let ids = Dictionary(
      uniqueKeysWithValues: try bridge.rendered().items.map { ($0.title, $0.id) })
    let shells = try XCTUnwrap(ids["Shells"])
    let arpeggios = try XCTUnwrap(ids["Arpeggios"])

    _ = try bridge.update(
      .item(.updateItemVariations(id: shells, variationIds: [], newLabels: ["Slow", "Swung"])))
    let afterSet = try bridge.rendered()
    let made = try XCTUnwrap(afterSet.items.first { $0.id == shells }?.variations)
    XCTAssertEqual(
      made.map(\.label), ["Slow", "Swung"],
      "the variations should land (err=\(afterSet.error ?? "nil"))")
    let slowId = try XCTUnwrap(made.first?.id)
    let swungId = try XCTUnwrap(made.last?.id)

    _ = try bridge.update(
      .item(.updateItemVariations(id: shells, variationIds: [swungId, slowId], newLabels: [])))
    let reordered = try XCTUnwrap(
      try bridge.rendered().items.first { $0.id == shells }?.variations)
    XCTAssertEqual(reordered.map(\.id), [swungId, slowId], "reordering keeps each id")

    _ = try bridge.update(
      .item(.updateItemVariations(id: arpeggios, variationIds: [], newLabels: ["slow"])))
    XCTAssertEqual(
      try bridge.rendered().items.first { $0.id == arpeggios }?.variations.map(\.id),
      [slowId], "a live label is reused, not duplicated")
  }

  // ── Builder reorder ────────────────────────────────────────────────────

  /// A built block of Clair de Lune with Hanon and Scales related, then
  /// Arpeggios standing alone after it.
  private func bridgeBuildingABlockAndAStandalone() throws -> RowsBridge {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    var ids: [String: String] = [:]
    for (title, kind) in [
      ("Clair de Lune", ItemKind.piece), ("Hanon No. 1", .exercise), ("Major Scales", .exercise),
      ("Arpeggios", .exercise),
    ] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: kind, composer: nil, key: nil, tempo: nil,
              notes: nil, tags: [], photoId: nil, variationLabels: []))))
      ids[title] = try XCTUnwrap(try bridge.rendered().items.first { $0.title == title }?.id)
    }
    let pieceId = try XCTUnwrap(ids["Clair de Lune"])
    for exercise in ["Hanon No. 1", "Major Scales"] {
      try bridge.link(exercise: try XCTUnwrap(ids[exercise]), to: pieceId)
    }
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: pieceId)))
    _ = try bridge.update(.session(.addToSetlist(itemId: try XCTUnwrap(ids["Arpeggios"]))))
    return bridge
  }

  /// A piece practised alongside but no longer linked offers the link button;
  /// linking it again withdraws the offer (#2233).
  func testRealBridgeUsedInOffersTheLinkOnlyWhileUnlinked() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    var ids: [String: String] = [:]
    for (title, kind) in [("Clair de Lune", ItemKind.piece), ("Hanon No. 1", .exercise)] {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: kind, composer: nil, key: nil, tempo: nil,
              notes: nil, tags: [], photoId: nil, variationLabels: []))))
      ids[title] = try XCTUnwrap(try bridge.rendered().items.first { $0.title == title }?.id)
    }
    let pieceId = try XCTUnwrap(ids["Clair de Lune"])
    let exerciseId = try XCTUnwrap(ids["Hanon No. 1"])
    try bridge.link(exercise: exerciseId, to: pieceId)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: pieceId)))
    _ = try bridge.update(.session(.startSession(now: "2026-09-04T09:00:00Z")))
    for minute in 1...3 where try bridge.rendered().summary == nil {
      let now = "2026-09-04T09:0\(minute):00Z"
      _ = try bridge.update(
        .session(.nextItem(now: now, nextItemStartedAt: now, reading: .silent)))
    }
    XCTAssertNotNil(try bridge.rendered().summary, "the block plays through to the summary")
    try acknowledgeSave(
      bridge, try bridge.update(.session(.saveSession(now: "2026-09-04T09:06:00Z"))))
    try bridge.unlink(exercise: exerciseId, from: pieceId)

    func row() throws -> ExerciseUsageView {
      let exercise = try XCTUnwrap(try bridge.rendered().items.first { $0.id == exerciseId })
      return try XCTUnwrap(exercise.usedIn.first { $0.piece?.id == pieceId })
    }
    XCTAssertNil(try bridge.rendered().error)
    XCTAssertTrue(try row().offersLink, "practised alongside, no longer linked")
    XCTAssertTrue(try row().pieceInLibrary)

    try bridge.link(exercise: exerciseId, to: pieceId)
    XCTAssertFalse(try row().offersLink, "linked again, so nothing to offer")
  }

  /// `moveRelated` crosses the wire and swaps the block's exercises; the
  /// piece still closes the block (#1957).
  func testRealBridgeMoveRelatedSwapsTheBlocksExercises() throws {
    let bridge = try bridgeBuildingABlockAndAStandalone()
    let before = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    let block = try XCTUnwrap(before.blocks.first { $0.groupId != nil })
    guard block.entries.count == 3 else {
      return XCTFail("both linked exercises join the piece's block, got \(block.entries.count)")
    }

    _ = try bridge.update(.session(.moveRelated(entryId: block.entries[1].id, newPosition: 0)))

    let after = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertNil(try bridge.rendered().error)
    XCTAssertEqual(
      after.blocks.first { $0.groupId == block.groupId }?.entries.map(\.id),
      [block.entries[1].id, block.entries[0].id, block.entries[2].id])
  }

  /// `entryVariations` is a new struct on the wire; the entry settings sheet
  /// reads its variations from it (#1957).
  func testRealBridgeBuilderEntryCarriesItsVariations() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Scales", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: ["C", "G"]))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuildingWith(itemId: itemId)))

    let building = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    let entryId = try XCTUnwrap(building.entries.first?.id)
    XCTAssertEqual(building.entryVariations.map(\.entryId), [entryId])
    XCTAssertEqual(building.entryVariations.first?.variations.map(\.label), ["C", "G"])
  }

  /// `moveUnit` crosses the wire: named by one of its exercises, the whole
  /// block moves past the standalone (#1957).
  func testRealBridgeMoveUnitMovesTheWholeBlock() throws {
    let bridge = try bridgeBuildingABlockAndAStandalone()
    let before = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    let block = try XCTUnwrap(before.blocks.first)

    _ = try bridge.update(.session(.moveUnit(entryId: block.entries[1].id, newPosition: 1)))

    let after = try XCTUnwrap(try bridge.rendered().buildingSetlist)
    XCTAssertNil(try bridge.rendered().error)
    XCTAssertEqual(after.blocks.map(\.pieceTitle), [nil, "Clair de Lune"])
    XCTAssertEqual(after.blocks.last?.entries.map(\.id), block.entries.map(\.id))
  }

  /// A block names the items elsewhere in the session that it cannot take
  /// (#2075); the list is the trailing field, so a slip reads as empty.
  func testRealBridgeBlockNamesWhatIsTakenElsewhere() throws {
    let bridge = try bridgeBuildingABlockAndAStandalone()
    let view = try bridge.rendered()
    XCTAssertNil(view.error)
    let arpeggiosId = try XCTUnwrap(view.items.first { $0.title == "Arpeggios" }?.id)
    let setlist = try XCTUnwrap(view.buildingSetlist)
    let block = try XCTUnwrap(setlist.blocks.first { $0.groupId != nil })
    XCTAssertEqual(block.takenElsewhere, [arpeggiosId])
    let standalone = try XCTUnwrap(setlist.blocks.first { $0.groupId == nil })
    XCTAssertEqual(standalone.takenElsewhere, [], "only a grouped block lists what it cannot take")
  }

  // ── Real bridge (full-field contract, #846 class) ──────────────────────

  /// Real-bridge full-field round trip for `SetlistEntryView` and the
  /// `PlayView` under it (#846, #1083, #1420, #1499, #1739): drives
  /// every setter that reaches a single entry (intention, rep target, planned
  /// duration, ladder attribution, block grouping, reps, tempo + click pattern,
  /// notes, score) and asserts every field of the resulting projection, so a
  /// dropped field anywhere in that pair fails here even though each setter's
  /// own dedicated spot-check elsewhere would stay green.
  func testRealBridgeSessionEntryFullFieldRoundTrip() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Prelude in C", kind: .piece, composer: "J.S. Bach", key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let pieceId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Hanon No. 1", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let exerciseId = try XCTUnwrap(try bridge.rendered().items.first { $0.id != pieceId }?.id)
    try bridge.link(exercise: exerciseId, to: pieceId)
    _ = try bridge.update(
      .item(.updateItemVariations(id: exerciseId, variationIds: [], newLabels: ["Slow"])))
    let variantId = try XCTUnwrap(
      try bridge.rendered().items.first { $0.id == exerciseId }?.variations.first?.id)

    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: pieceId)))
    let building = try bridge.rendered()
    let entry = try XCTUnwrap(
      building.buildingSetlist?.entries.first { $0.itemId == exerciseId },
      "the linked exercise should form a block with the piece")
    let entryId = entry.id
    let groupId = try XCTUnwrap(entry.groupId, "the piece's related exercise forms a block")

    _ = try bridge.update(
      .session(.setEntryIntention(entryId: entryId, intention: "Warm up before the Prelude")))
    _ = try bridge.update(.session(.setEntryDuration(entryId: entryId, durationSecs: 300)))
    let pieceEntryId = try XCTUnwrap(
      building.buildingSetlist?.entries.first { $0.itemId == pieceId }?.id)
    _ = try bridge.update(.session(.setEntryDuration(entryId: pieceEntryId, durationSecs: 600)))
    // A fully timed plan is fitted to the length at the start (#3112), so the two add up to it.
    _ = try bridge.update(.session(.setSessionLength(lengthMins: 15)))
    _ = try bridge.update(
      .session(.setEntryVariations(entryId: entryId, variationIds: [variantId])))

    _ = try bridge.update(.session(.startSession(now: "2026-09-04T09:00:00Z")))
    let click = ClickState(metre: Metre(beats: 4, unit: 8, groups: [2, 2]), sounding: 0b0101)
    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-09-04T09:04:00Z", nextItemStartedAt: "2026-09-04T09:04:00Z",
          reading: TempoReading(bpm: 176, clickSounding: true, click: click))))

    let playId = try XCTUnwrap(
      try bridge.rendered().activeSession?.entries.first { $0.id == entryId }?.plays.last?.id,
      "the completed entry records the stretch it was practised as")
    _ = try bridge.update(
      .session(.updateEntryNotes(entryId: entryId, notes: "Fingers not fully relaxed yet")))
    _ = try bridge.update(
      .session(.updateEntryScore(entryId: entryId, playId: playId, score: 6)))

    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-09-04T09:10:00Z", nextItemStartedAt: "2026-09-04T09:10:00Z", reading: .silent))
    )

    let view = try bridge.rendered()
    XCTAssertNil(view.error, "every setter must decode cleanly (#846)")
    let summary = try XCTUnwrap(view.summary)
    let final = try XCTUnwrap(summary.entries.first { $0.id == entryId })

    XCTAssertEqual(final.itemId, exerciseId)
    XCTAssertEqual(final.itemTitle, "Hanon No. 1")
    XCTAssertEqual(final.itemType, .exercise)
    XCTAssertEqual(final.position, 0, "the related exercise leads the block")
    XCTAssertFalse(final.durationDisplay.isEmpty)
    XCTAssertEqual(final.status, .completed)
    XCTAssertEqual(final.notes, "Fingers not fully relaxed yet")
    XCTAssertEqual(final.intention, "Warm up before the Prelude")
    XCTAssertEqual(final.plannedDurationSecs, 300)
    XCTAssertNotNil(final.plannedDurationDisplay)
    XCTAssertEqual(final.groupId, groupId)
    XCTAssertEqual(final.plannedVariationIds, [variantId])
    XCTAssertEqual(final.plannedLabel, "Slow")
    XCTAssertEqual(final.scoreSummary, 6, "one play's mark is the whole entry's")

    XCTAssertEqual(final.plays.count, 1, "one stretch of practice, never switched")
    let play = try XCTUnwrap(final.plays.last)
    XCTAssertEqual(play.id, playId)
    XCTAssertEqual(play.variationIds, [], "a practice starts plain; the plan only suggests")
    XCTAssertNil(play.label)
    XCTAssertFalse(play.durationDisplay.isEmpty)
    XCTAssertEqual(play.score, 6)
    XCTAssertEqual(
      play.metaParts, [play.durationDisplay, "♪\u{00A0}=\u{00A0}176"],
      "read in the quavers the metronome counted (#2543)")
    XCTAssertEqual(play.achievedTempo, 88, "176 quavers halves to 88 crotchets")
    XCTAssertEqual(play.tempoDisplay, 176, "and reads back in the click's quavers")
    XCTAssertEqual(play.clickPattern, click)
  }

  /// Real-bridge cross-domain round trip (#846, #1083): a score on a play in
  /// a variation must reappear as that variation's `latestScore` and
  /// `scoreHistory` once the session is saved, a derivation that crosses BOTH
  /// the session and item domains, so a wire break in either side can hide
  /// behind the other's fields looking fine.
  func testRealBridgeVariationScoreAggregatesIntoTheItemsView() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Hanon No. 1", kind: .exercise, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)
    _ = try bridge.update(
      .item(.updateItemVariations(id: itemId, variationIds: [], newLabels: ["Slow", "Fast"])))
    let ladder = try XCTUnwrap(try bridge.rendered().items.first?.variations)
    let slowId = try XCTUnwrap(ladder.first { $0.label == "Slow" }?.id)
    let fastId = try XCTUnwrap(ladder.first { $0.label == "Fast" }?.id)

    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
    let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.first?.id)
    _ = try bridge.update(.session(.startSession(now: "2026-09-04T09:00:00Z")))
    _ = try bridge.update(
      .session(
        .switchPlay(
          entryId: entryId, key: nil, variationIds: [slowId],
          now: "2026-09-04T09:00:00Z", reading: .silent)))
    _ = try bridge.update(
      .session(
        .nextItem(
          now: "2026-09-04T09:05:00Z", nextItemStartedAt: "2026-09-04T09:05:00Z", reading: .silent))
    )
    let playId = try XCTUnwrap(try bridge.rendered().summary?.entries.first?.plays.last?.id)
    _ = try bridge.update(
      .session(.updateEntryScore(entryId: entryId, playId: playId, score: 8)))
    try acknowledgeSave(
      bridge, try bridge.update(.session(.saveSession(now: "2026-09-04T09:06:00Z"))))

    let view = try bridge.rendered()
    XCTAssertNil(view.error, "the score, attribution and save must all decode cleanly (#846)")
    let item = try XCTUnwrap(view.items.first { $0.id == itemId })
    let slow = try XCTUnwrap(item.variations.first { $0.id == slowId })
    let fast = try XCTUnwrap(item.variations.first { $0.id == fastId })

    XCTAssertEqual(slow.latestScore, 8, "the score attributed to Slow must land on Slow, not Fast")
    let historyEntry = try XCTUnwrap(slow.scoreHistory.first)
    XCTAssertEqual(historyEntry.score, 8)
    XCTAssertFalse(historyEntry.sessionId.isEmpty)
    XCTAssertNotNil(SessionClock.parseRFC3339(historyEntry.sessionDate))

    XCTAssertNil(fast.latestScore, "Fast was never practised")
    XCTAssertTrue(fast.scoreHistory.isEmpty)
  }

  func testRealBridgeScoreTrendRunsFromTheOldestMarkToTheNewest() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Clair de Lune", kind: .piece, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)

    for (day, score) in [("2026-09-04", UInt8(5)), ("2026-09-05", UInt8(7))] {
      _ = try bridge.update(.session(.startBuilding))
      _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.first?.id)
      _ = try bridge.update(.session(.startSession(now: "\(day)T09:00:00Z")))
      _ = try bridge.update(
        .session(
          .nextItem(
            now: "\(day)T09:05:00Z", nextItemStartedAt: "\(day)T09:05:00Z", reading: .silent)))
      let playId = try XCTUnwrap(try bridge.rendered().summary?.entries.first?.plays.last?.id)
      _ = try bridge.update(
        .session(.updateEntryScore(entryId: entryId, playId: playId, score: score)))
      try acknowledgeSave(
        bridge, try bridge.update(.session(.saveSession(now: "\(day)T09:06:00Z"))))
    }

    let view = try bridge.rendered()
    XCTAssertNil(view.error)
    let practice = try XCTUnwrap(view.items.first { $0.id == itemId }?.practice)
    XCTAssertEqual(practice.scoreTrend, ScoreTrend(from: 5, to: 7))
  }

  // The core reads the wall clock for "this week", so both sessions are timed
  // back from now (#2399).
  func testRealBridgeProgressSaysClimbingOnlyWhenAMarkRose() throws {
    var utc = Calendar(identifier: .iso8601)
    utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let now = Date()
    let thisWeek = now.addingTimeInterval(-600)
    try XCTSkipIf(
      utc.component(.weekOfYear, from: thisWeek) != utc.component(.weekOfYear, from: now),
      "minutes after Monday midnight UTC, neither session would fall in this week")
    let iso = ISO8601DateFormatter()
    let at = { (start: Date, minutes: Double) in
      iso.string(from: start.addingTimeInterval(minutes * 60))
    }

    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Clair de Lune", kind: .piece, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try XCTUnwrap(try bridge.rendered().items.first?.id)

    func play(at start: Date, score: UInt8) throws {
      _ = try bridge.update(.session(.startBuilding))
      _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.first?.id)
      _ = try bridge.update(.session(.startSession(now: at(start, 0))))
      _ = try bridge.update(
        .session(.nextItem(now: at(start, 5), nextItemStartedAt: at(start, 5), reading: .silent)))
      let playId = try XCTUnwrap(try bridge.rendered().summary?.entries.first?.plays.last?.id)
      _ = try bridge.update(
        .session(.updateEntryScore(entryId: entryId, playId: playId, score: score)))
      try acknowledgeSave(bridge, try bridge.update(.session(.saveSession(now: at(start, 6)))))
    }

    try play(at: thisWeek.addingTimeInterval(-7 * 86_400), score: 5)
    XCTAssertNil(
      try XCTUnwrap(bridge.rendered().analytics).climbing, "nothing marked this week yet")

    try play(at: thisWeek, score: 7)
    XCTAssertEqual(
      try bridge.rendered().analytics?.climbing, "Climbing steadily across 1 item.")
    let change = try XCTUnwrap(try bridge.rendered().analytics?.scoreChanges.first)
    XCTAssertNil(change.subtitle)
    XCTAssertEqual(change.spoken, "Clair de Lune, mastery up from 5 to 7")
    XCTAssertEqual(change.direction, .up, "the row colours a rise from the core's word (#2551)")
  }

  /// One variation marked on two items pools on Progress (#2250), a view
  /// that crosses the wire inside `AnalyticsView`, so a stub cannot catch a drop (#846).
  func testRealBridgeProgressPoolsAVariationAcrossItems() throws {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    func addExercise(_ title: String) throws -> String {
      _ = try bridge.update(
        .item(
          .add(
            CreateItem(
              title: title, kind: .exercise, composer: nil, key: nil,
              tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
      return try XCTUnwrap(try bridge.rendered().items.first { $0.title == title }?.id)
    }
    let scales = try addExercise("Major Scales")
    _ = try bridge.update(
      .item(.updateItemVariations(id: scales, variationIds: [], newLabels: ["Dotted rhythms"])))
    let dotted = try XCTUnwrap(
      try bridge.rendered().items.first { $0.id == scales }?.variations.first?.id)
    let arpeggios = try addExercise("Arpeggios")
    _ = try bridge.update(
      .item(.updateItemVariations(id: arpeggios, variationIds: [dotted], newLabels: [])))

    func play(_ itemId: String, day: String, score: UInt8) throws {
      _ = try bridge.update(.session(.startBuilding))
      _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
      let entryId = try XCTUnwrap(try bridge.rendered().buildingSetlist?.entries.first?.id)
      _ = try bridge.update(.session(.startSession(now: "\(day)T09:00:00Z")))
      _ = try bridge.update(
        .session(
          .switchPlay(
            entryId: entryId, key: nil, variationIds: [dotted],
            now: "\(day)T09:00:00Z", reading: .silent)))
      _ = try bridge.update(
        .session(
          .nextItem(
            now: "\(day)T09:05:00Z", nextItemStartedAt: "\(day)T09:05:00Z", reading: .silent)))
      let playId = try XCTUnwrap(try bridge.rendered().summary?.entries.first?.plays.last?.id)
      _ = try bridge.update(
        .session(.updateEntryScore(entryId: entryId, playId: playId, score: score)))
      try acknowledgeSave(
        bridge, try bridge.update(.session(.saveSession(now: "\(day)T09:06:00Z"))))
    }
    try play(scales, day: "2026-09-04", score: 9)
    try play(arpeggios, day: "2026-09-05", score: 5)

    let view = try bridge.rendered()
    XCTAssertNil(view.error)
    let pooled: [PooledMarkView] = try XCTUnwrap(view.analytics?.pooledVariations)
    XCTAssertEqual(pooled.map(\.label), ["Dotted rhythms"])
    XCTAssertEqual(pooled.first?.caption, "Solid on 1 of 2 items")
    XCTAssertEqual(pooled.first?.spoken, "Dotted rhythms, Solid on 1 of 2 items")
    XCTAssertEqual(pooled.first?.solid, 1)
    XCTAssertEqual(pooled.first?.total, 2)
    let weeks: [ConsistencyWeekView] = try XCTUnwrap(view.analytics?.consistencyWeeks)
    XCTAssertEqual(weeks.map(\.label), ["W1", "W2", "W3", "W4", "Now"])
    XCTAssertEqual(weeks.last?.isCurrent, true)
    XCTAssertEqual(weeks.last?.spoken, "This week: \(weeks.last?.minutes ?? 0) minutes")
    XCTAssertEqual(view.analytics?.bestWeek.hasPrefix("Best week · "), true)
  }
}
