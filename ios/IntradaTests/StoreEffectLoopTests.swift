import IntradaCoreFFI
import SharedTypes
import XCTest

@testable import Intrada

@MainActor
final class StoreEffectLoopTests: XCTestCase {

  // ── Effect dispatch ────────────────────────────────────────────────────

  func testInitRendersInitialViewModel() {
    let bridge = FakeBridge()
    let store = Store(bridge: bridge)
    XCTAssertNotNil(store.viewModel, "init should seed the ViewModel from the bridge")
    XCTAssertEqual(bridge.viewCallCount, 1)
  }

  func testRenderEffectRefreshesViewModel() {
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 1, effect: .render(RenderOperation()))] }
    let store = Store(bridge: bridge)

    bridge.nextViewModel = {
      var vm = try emptyViewModel()
      vm.error = "refreshed"
      return vm
    }
    store.send(.setQuery(nil))

    XCTAssertEqual(store.viewModel?.error, "refreshed", "render effect should re-read view()")
  }

  func testSaveSessionInProgressEffectWritesBlobAndClearRemovesIt() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "sip-\(UUID().uuidString)"))
    let active = ActiveSession(
      id: "s-crash", entries: [], currentIndex: 0,
      currentItemStartedAt: "2026-07-14T10:00:00Z", sessionStartedAt: "2026-07-14T10:00:00Z",
      reflection: nil, lengthMins: nil, finishOnTime: true)
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in
      [Request(id: 1, effect: .app(.saveSessionInProgress(active)))]
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.send(.setQuery(nil))

    let pending = try XCTUnwrap(
      store.pendingSessionInProgress(), "the save effect must persist a recoverable blob")
    XCTAssertEqual(pending.id, "s-crash")
    XCTAssertNotNil(defaults.data(forKey: Store.sessionInProgressKey))

    bridge.updateHandler = { _ in [Request(id: 2, effect: .app(.clearSessionInProgress))] }
    store.send(.setQuery(nil))
    XCTAssertNil(
      store.pendingSessionInProgress(), "the clear effect must remove the recoverable blob")
  }

  /// A practice saved before the blob changed shape is never half restored:
  /// its key goes, the current one stays, and the core is told (#2246).
  func testARetiredPracticeIsClearedAndReported() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "sip-\(UUID().uuidString)"))
    let retiredKey = "intrada.session-in-progress.v\(sessionBlobVersion() - 1)"
    defaults.set(Data([1, 2, 3]), forKey: retiredKey)
    let current = ActiveSession(
      id: "s-current", entries: [], currentIndex: 0,
      currentItemStartedAt: "2026-07-14T10:00:00Z", sessionStartedAt: "2026-07-14T10:00:00Z",
      reflection: nil, lengthMins: nil, finishOnTime: true)
    let currentBytes = Data(try current.bincodeSerialize())
    defaults.set(currentBytes, forKey: Store.sessionInProgressKey)
    var sent: [Event] = []
    let bridge = FakeBridge()
    bridge.updateHandler = { event in
      sent.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.loadRecoverableSession()

    XCTAssertNil(defaults.data(forKey: retiredKey))
    XCTAssertEqual(defaults.data(forKey: Store.sessionInProgressKey), currentBytes)
    XCTAssertEqual(sent.last, .session(.retiredSessionFound))
    XCTAssertEqual(store.recoverableSession?.id, "s-current")

    sent = []
    store.loadRecoverableSession()
    XCTAssertTrue(sent.isEmpty, "said once, not on every launch")
  }

  func testDiscardSessionInProgressRemovesBlobWithoutCoreEvent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "sip-\(UUID().uuidString)"))
    let active = ActiveSession(
      id: "s-stale", entries: [], currentIndex: 0,
      currentItemStartedAt: "2026-07-14T10:00:00Z", sessionStartedAt: "2026-07-14T10:00:00Z",
      reflection: nil, lengthMins: nil, finishOnTime: true)
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in
      [Request(id: 1, effect: .app(.saveSessionInProgress(active)))]
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)
    store.send(.setQuery(nil))
    store.recoverableSession = store.pendingSessionInProgress()
    XCTAssertNotNil(store.recoverableSession)

    store.discardSessionInProgress()

    XCTAssertNil(store.pendingSessionInProgress())
    XCTAssertNil(store.recoverableSession)
  }

  func testARefusedStartKeepsTheWaitingSession() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "sip-\(UUID().uuidString)"))
    let store = Store(bridge: LiveBridge(), sortDefaults: defaults)
    store.recoverableSession = ActiveSession(
      id: "s-waiting", entries: [], currentIndex: 0,
      currentItemStartedAt: "2026-07-14T10:00:00Z", sessionStartedAt: "2026-07-14T10:00:00Z",
      reflection: nil, lengthMins: nil, finishOnTime: true)
    store.send(.session(.startBuilding))

    store.startReplacingRecoverableSession(.session(.startSession(now: "2026-07-14T11:00:00Z")))

    XCTAssertNotNil(store.viewModel?.error, "the core refuses an empty session")
    XCTAssertEqual(store.recoverableSession?.id, "s-waiting")
  }

  func testAppEffectIsNotResolved() {
    // Why never resolve: testRealBridgeAppEffectIsNeverResolved (#882).
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 7, effect: .app(.clearSessionInProgress))] }
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))

    XCTAssertTrue(bridge.emptyResolved.isEmpty, "app effect must not be resolved")
  }

  func testPersistenceLoadResolvesFromStore() async {
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 8, effect: .persistence(.loadItems))] }
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))
    await store.settle()

    XCTAssertEqual(bridge.persistenceResolved.first?.id, 8)
    guard case .items(let items) = bridge.persistenceResolved.first?.output else {
      return XCTFail(
        "expected .items, got \(String(describing: bridge.persistenceResolved.first?.output))")
    }
    XCTAssertTrue(items.isEmpty, "fresh in-memory store has no rows")
  }

  func testPersistenceWriteFailureResolvesFailed() async {
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in
      [Request(id: 9, effect: .persistence(.saveItem(LibraryItemFixture.record())))]
    }
    let store = Store(bridge: bridge, store: FailingStore())

    store.send(.setQuery(nil))
    await store.settle()

    XCTAssertEqual(
      bridge.persistenceResolved.first?.output, .failed,
      "a failing local store must resolve .failed, not a phantom .ack")
  }

  func testBatchProcessesEveryRequest() {
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in
      [
        Request(id: 1, effect: .app(.clearSessionInProgress)),
        Request(id: 2, effect: .render(RenderOperation())),
      ]
    }
    let store = Store(bridge: bridge)

    bridge.nextViewModel = {
      var vm = try emptyViewModel()
      vm.error = "batched"
      return vm
    }
    store.send(.setQuery(nil))

    XCTAssertTrue(bridge.emptyResolved.isEmpty, "app effect must not be resolved")
    XCTAssertEqual(store.viewModel?.error, "batched", "render after the app effect still runs")
  }

  // ── Library sort persistence ───────────────────────────────────────────

  func testSaveLibrarySortEffectWritesToDefaults() throws {
    let defaults = UserDefaults(suiteName: "sort-test-\(UUID().uuidString)")!
    let sort = LibrarySort(field: .title, direction: .ascending)
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 5, effect: .app(.saveLibrarySort(sort)))] }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.send(.setQuery(nil))

    let data = try XCTUnwrap(defaults.data(forKey: Store.sortDefaultsKey))
    let restored = try LibrarySort.bincodeDeserialize(input: [UInt8](data))
    XCTAssertEqual(restored, sort, "save effect persists the chosen sort")
    XCTAssertTrue(bridge.emptyResolved.isEmpty, "the app effect must not be resolved (#882)")
  }

  func testRestorePersistedSortReplaysSetSort() throws {
    let defaults = UserDefaults(suiteName: "sort-test-\(UUID().uuidString)")!
    let sort = LibrarySort(field: .lastPracticed, direction: .ascending)
    defaults.set(Data(try sort.bincodeSerialize()), forKey: Store.sortDefaultsKey)

    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedSort()

    XCTAssertEqual(
      sentEvents, [.setSort(sort)], "restore re-dispatches SetSort with the stored order")
  }

  func testRestorePersistedSortNoopWhenAbsent() {
    let defaults = UserDefaults(suiteName: "sort-test-\(UUID().uuidString)")!
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedSort()

    XCTAssertTrue(sentEvents.isEmpty, "no stored sort → no event")
  }

  // ── Profile persistence ────────────────────────────────────────────────

  func testSaveProfileEffectWritesToDefaultsUnderVersionedKey() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "profile-\(UUID().uuidString)"))
    let profile = Profile(name: "Jon", instrument: "Piano", iconChoice: .harp, colour: .sky)
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 7, effect: .app(.saveProfile(profile)))] }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.send(.setQuery(nil))

    let data = try XCTUnwrap(defaults.data(forKey: Store.profileDefaultsKey))
    let restored = try Profile.bincodeDeserialize(input: [UInt8](data))
    XCTAssertEqual(restored, profile, "save effect persists the profile")
    XCTAssertTrue(bridge.emptyResolved.isEmpty, "the app effect must not be resolved (#882)")
  }

  func testRestorePersistedProfileReplaysLoaded() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "profile-\(UUID().uuidString)"))
    let profile = Profile(name: "Jon", instrument: "Cello", iconChoice: nil, colour: .butter)
    defaults.set(Data(try profile.bincodeSerialize()), forKey: Store.profileDefaultsKey)

    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedProfile()

    XCTAssertEqual(
      sentEvents, [.profile(.loaded(profile))],
      "restore replays Loaded, never Save, so nothing is re-validated or re-written")
  }

  func testForgetPersistedProfileDefaultsAndFirstRunRemovesTheBlobs() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "profile-\(UUID().uuidString)"))
    let profile = Profile(name: "Jon", instrument: "Cello", iconChoice: nil, colour: .butter)
    defaults.set(Data(try profile.bincodeSerialize()), forKey: Store.profileDefaultsKey)
    let practice = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: nil, startWithWarmUp: true, itemMinutes: nil)
    defaults.set(Data(try practice.bincodeSerialize()), forKey: Store.practiceDefaultsKey)
    let firstRun = FirstRun(welcomeSeen: true)
    defaults.set(Data(try firstRun.bincodeSerialize()), forKey: Store.firstRunKey)
    let store = Store(bridge: FakeBridge(), sortDefaults: defaults)

    store.forgetPersistedProfileDefaultsAndFirstRun()

    XCTAssertNil(defaults.data(forKey: Store.profileDefaultsKey), "the reset flag's job")
    XCTAssertNil(defaults.data(forKey: Store.practiceDefaultsKey), "the reset flag's job")
    XCTAssertNil(
      defaults.data(forKey: Store.firstRunKey), "a UI test on an empty store meets the welcome")
  }

  func testRestorePersistedProfileNoopWhenAbsent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "profile-\(UUID().uuidString)"))
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedProfile()

    XCTAssertTrue(sentEvents.isEmpty, "no stored profile, no event")
  }

  // ── Practice defaults persistence ──────────────────────────────────────

  private let version4Key = "intrada.practice-defaults.v4"  // gitleaks:allow
  private let version2Key = "intrada.practice-defaults.v2"  // gitleaks:allow

  func testSavePracticeDefaultsEffectWritesToDefaultsUnderItsOwnKey() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let saved = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: nil, startWithWarmUp: false, itemMinutes: 12)
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 7, effect: .app(.savePracticeDefaults(saved)))] }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.send(.setQuery(nil))

    let data = try XCTUnwrap(defaults.data(forKey: Store.practiceDefaultsKey))
    XCTAssertEqual(try PracticeDefaults.bincodeDeserialize(input: [UInt8](data)), saved)
    XCTAssertNil(
      defaults.data(forKey: Store.profileDefaultsKey), "the profile blob is never touched")
    XCTAssertTrue(bridge.emptyResolved.isEmpty, "the app effect must not be resolved (#882)")
  }

  func testRestorePersistedPracticeDefaultsReplaysLoaded() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let saved = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: nil, startWithWarmUp: false, itemMinutes: 12)
    defaults.set(Data(try saved.bincodeSerialize()), forKey: Store.practiceDefaultsKey)
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertEqual(sentEvents, [.practiceDefaults(.loaded(saved))])
  }

  /// Saves a carried blob in the new shape as the core does, unless its bytes
  /// are in `undecodable`, which the core refuses and writes nothing for.
  private func carryingBridge(
    undecodable: [[UInt8]] = [], sent: @escaping (Event) -> Void
  ) -> FakeBridge {
    let saved = PracticeDefaults(
      click: .everyBeat, sessionLengthMins: 30, startWithWarmUp: true, itemMinutes: 10)
    let bridge = FakeBridge()
    bridge.updateHandler = { event in
      sent(event)
      guard case .practiceDefaults(.carried(_, let bytes)) = event, !undecodable.contains(bytes)
      else { return [] }
      return [Request(id: 7, effect: .app(.savePracticeDefaults(saved)))]
    }
    return bridge
  }

  private func carriedOnly(_ events: [Event]) -> [Event] {
    events.filter {
      if case .practiceDefaults(.carried) = $0 { return true }
      return false
    }
  }

  /// A device updating from version 2 holds only the old key: its bytes go to
  /// the core once, and the key goes with them (#2791, #3006).
  func testAVersion2BlobIsSentToTheCoreOnceAndItsKeyCleared() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let version2: [UInt8] = [0x05, 0x01, 0x00, 0x00, 0x00, 0x01, 0x19, 0x00]
    defaults.set(Data(version2), forKey: version2Key)
    var sentEvents: [Event] = []
    let bridge = carryingBridge { sentEvents.append($0) }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()
    store.restorePersistedPracticeDefaults()

    XCTAssertEqual(
      carriedOnly(sentEvents), [.practiceDefaults(.carried(version: 2, bytes: version2))])
    XCTAssertNil(defaults.data(forKey: version2Key))
  }

  /// A device updating from version 4 sends those bytes, the newest it holds,
  /// and both older keys go (#3111).
  func testAVersion4BlobIsSentBeforeAVersion2OneAndBothKeysCleared() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let version4: [UInt8] = [0x01, 0, 0, 0, 0x01, 0x19, 0x00, 0x00]
    defaults.set(Data(version4), forKey: version4Key)
    defaults.set(Data([0x0a, 0, 0, 0, 0, 0]), forKey: version2Key)
    var sentEvents: [Event] = []
    let bridge = carryingBridge { sentEvents.append($0) }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertEqual(
      carriedOnly(sentEvents), [.practiceDefaults(.carried(version: 4, bytes: version4))])
    XCTAssertNil(defaults.data(forKey: version4Key))
    XCTAssertNil(defaults.data(forKey: version2Key))
  }

  /// Version 4 bytes the core cannot read save nothing, so the version 2 blob
  /// is sent next rather than cleared unsent (#3111).
  func testAVersion4BlobThatFailsToDecodeFallsBackToTheVersion2One() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let version4: [UInt8] = [0x01, 0, 0]
    let version2: [UInt8] = [0x05, 0x01, 0x00, 0x00, 0x00, 0x01, 0x19, 0x00]
    defaults.set(Data(version4), forKey: version4Key)
    defaults.set(Data(version2), forKey: version2Key)
    var sentEvents: [Event] = []
    let bridge = carryingBridge(undecodable: [version4]) { sentEvents.append($0) }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertEqual(
      carriedOnly(sentEvents),
      [
        .practiceDefaults(.carried(version: 4, bytes: version4)),
        .practiceDefaults(.carried(version: 2, bytes: version2)),
      ])
    XCTAssertNotNil(defaults.data(forKey: Store.practiceDefaultsKey))
    XCTAssertNil(defaults.data(forKey: version4Key))
    XCTAssertNil(defaults.data(forKey: version2Key))
  }

  /// With nothing saved, the only older blob stays for a later build to read.
  func testAnOlderBlobThatSavesNothingKeepsItsKey() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let version4: [UInt8] = [0x01, 0, 0]
    defaults.set(Data(version4), forKey: version4Key)
    let bridge = carryingBridge(undecodable: [version4]) { _ in }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertNil(defaults.data(forKey: Store.practiceDefaultsKey))
    XCTAssertEqual(defaults.data(forKey: version4Key), Data(version4))
  }

  func testAVersion2BlobBesideACurrentOneIsClearedUnsent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    defaults.set(Data([0x0a, 0, 0, 0, 0, 0]), forKey: version2Key)
    let saved = PracticeDefaults(
      click: .twoAndFour, sessionLengthMins: 25, startWithWarmUp: true, itemMinutes: 10)
    defaults.set(Data(try saved.bincodeSerialize()), forKey: Store.practiceDefaultsKey)
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertEqual(sentEvents, [.practiceDefaults(.loaded(saved))])
    XCTAssertNil(defaults.data(forKey: version2Key))
  }

  func testAnOrphanVersion3BlobIsClearedUnsent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let orphanKey = "intrada.practice-defaults.v3"  // gitleaks:allow
    defaults.set(Data([0x05, 0, 0, 0, 0, 0]), forKey: orphanKey)
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertTrue(sentEvents.isEmpty)
    XCTAssertNil(defaults.data(forKey: orphanKey))
  }

  func testRestorePersistedPracticeDefaultsNoopWhenAbsent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "practice-\(UUID().uuidString)"))
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedPracticeDefaults()

    XCTAssertTrue(sentEvents.isEmpty, "nothing stored, no event")
  }

  // ── First run persistence ──────────────────────────────────────────────

  func testSaveFirstRunEffectWritesToDefaultsUnderItsOwnKey() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "first-run-\(UUID().uuidString)"))
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in
      [Request(id: 7, effect: .app(.saveFirstRun(FirstRun(welcomeSeen: true))))]
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.send(.setQuery(nil))

    let data = try XCTUnwrap(defaults.data(forKey: Store.firstRunKey))
    XCTAssertEqual(
      try FirstRun.bincodeDeserialize(input: [UInt8](data)), FirstRun(welcomeSeen: true))
    XCTAssertNil(
      defaults.data(forKey: Store.profileDefaultsKey), "the profile blob is never touched")
    XCTAssertTrue(bridge.emptyResolved.isEmpty, "the app effect must not be resolved (#882)")
  }

  func testRestorePersistedFirstRunNoopWhenAbsent() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "first-run-\(UUID().uuidString)"))
    let bridge = FakeBridge()
    var sentEvents: [Event] = []
    bridge.updateHandler = { event in
      sentEvents.append(event)
      return []
    }
    let store = Store(bridge: bridge, sortDefaults: defaults)

    store.restorePersistedFirstRun()

    XCTAssertTrue(sentEvents.isEmpty, "nothing stored, no event")
  }

  /// Skip on one launch, a fresh core on the next: the welcome stays away,
  /// through the real bridge both times (#846).
  func testWelcomeStaysDismissedAcrossARestart() async throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "first-run-\(UUID().uuidString)"))
    let first = Store(bridge: LiveBridge(), sortDefaults: defaults)
    first.send(.startApp)
    await first.settle()
    XCTAssertEqual(first.viewModel?.firstRun.showsWelcome, true, "an empty install greets")

    first.send(.firstRun(.skipWelcome))
    XCTAssertEqual(first.viewModel?.firstRun.showsWelcome, false)

    let second = Store(bridge: LiveBridge(), sortDefaults: defaults)
    second.send(.startApp)
    second.restorePersistedFirstRun()
    await second.settle()
    XCTAssertEqual(second.viewModel?.firstRun.showsWelcome, false, "dismissed stays dismissed")
  }

  // ── Failure-soft (guarded) ─────────────────────────────────────────────

  func testUpdateThrowIsSwallowedWithoutCrashing() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = TestError()
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))

    XCTAssertTrue(bridge.persistenceResolved.isEmpty)
    XCTAssertTrue(bridge.emptyResolved.isEmpty)
    XCTAssertNotNil(store.viewModel, "a thrown update should fail soft, not wipe the ViewModel")
    XCTAssertFalse(store.halted, "one plain throw is soft, not the end of the launch")
  }

  // ── Halt on a core panic (#1946) ───────────────────────────────────────

  func testCorePanicHaltsTheStoreOnTheFirstSend() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = CorePanic(underlying: TestError())
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))

    XCTAssertTrue(store.halted, "a panic poisons the core's model lock; nothing after it can work")
    XCTAssertNotNil(store.viewModel, "the last screen stays up under the banner")
  }

  func testHaltedStoreNeverReachesTheBridgeAgain() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = CorePanic(underlying: TestError())
    let store = Store(bridge: bridge)
    store.send(.setQuery(nil))
    let callsAtHalt = bridge.events.count + bridge.viewCallCount

    store.send(.setQuery(nil))

    XCTAssertEqual(
      bridge.events.count + bridge.viewCallCount, callsAtHalt,
      "a halted store refuses the send itself: one report, not one per tap")
  }

  func testTwoConsecutiveBridgeFailuresHaltTheStore() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = TestError()
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))
    XCTAssertFalse(store.halted)
    store.send(.setQuery(nil))

    XCTAssertTrue(store.halted, "a second failure in a row is a broken bridge, not a blip")
  }

  func testASuccessBetweenTwoFailuresKeepsTheStoreAlive() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = TestError()
    let store = Store(bridge: bridge)

    store.send(.setQuery(nil))
    bridge.throwOnUpdate = nil
    store.send(.setQuery(nil))
    bridge.throwOnUpdate = TestError()
    store.send(.setQuery(nil))

    XCTAssertFalse(store.halted, "the run resets on a send the bridge accepts")
  }

  func testHaltedStoreRefusesEverySend() {
    let bridge = FakeBridge()
    bridge.throwOnUpdate = CorePanic(underlying: TestError())
    let store = Store(bridge: bridge)
    store.send(.setQuery(nil))
    bridge.throwOnUpdate = nil

    XCTAssertFalse(
      store.sendAccepted(.setQuery(nil)),
      "a send that never reached the core must not fire a success haptic (#1937)")
  }

  func testCorePanicAtInitHaltsTheStore() {
    let bridge = FakeBridge()
    bridge.throwOnView = CorePanic(underlying: TestError())
    let store = Store(bridge: bridge)

    XCTAssertTrue(store.halted)
    XCTAssertNil(store.viewModel)
  }

  func testViewThrowAtInitLeavesViewModelNil() {
    let bridge = FakeBridge()
    bridge.throwOnView = TestError()
    let store = Store(bridge: bridge)

    XCTAssertNil(store.viewModel, "a thrown view() should leave nil (loading state), not crash")
  }

  func testResolveChainedRenderRefreshesView() async {
    let bridge = FakeBridge()
    bridge.updateHandler = { _ in [Request(id: 4, effect: .persistence(.loadItems))] }
    bridge.resolveHandler = { _ in [Request(id: 2, effect: .render(RenderOperation()))] }
    let store = Store(bridge: bridge)

    bridge.nextViewModel = {
      var vm = try emptyViewModel()
      vm.error = "post-resolve"
      return vm
    }
    store.send(.setQuery(nil))
    await store.settle()

    XCTAssertEqual(
      store.viewModel?.error, "post-resolve", "render from a resolve should refresh view")
  }

  // ── Real bridge (app-wide events) ──────────────────────────────────────

  /// Real-bridge profile round-trip (#846): the Swift-encoded `Profile` must
  /// decode in the core, and the derived view must ride back.
  func testRealBridgeProfileSaveProjectsTheView() throws {
    let bridge = LiveBridge()
    _ = try bridge.update(.startApp)

    let requests = try bridge.update(
      .profile(
        .save(
          Profile(name: "  Jon ", instrument: "Double bass", iconChoice: .cello, colour: .coral))))
    let saved = requests.compactMap { request -> Profile? in
      if case .app(.saveProfile(let profile)) = request.effect { return profile }
      return nil
    }
    XCTAssertEqual(saved.map(\.name), ["Jon"], "the save effect carries the trimmed profile")
    XCTAssertEqual(saved.map(\.iconChoice), [nil], "picking the suggested icon stores no choice")

    let view = try bridge.view().profile
    XCTAssertEqual(view.name, "Jon")
    XCTAssertEqual(view.instrument, "Double bass")
    XCTAssertEqual(view.suggestedIcon, .cello)
    XCTAssertEqual(view.icon, .cello)
    XCTAssertFalse(view.iconChosen)
    XCTAssertEqual(view.colour, .coral)
    XCTAssertTrue(
      view.instrumentNames.contains("Double bass"), "the autocomplete's names cross the bridge")
    XCTAssertTrue(
      ["Morning, Jon", "Afternoon, Jon", "Evening, Jon"].contains(view.greeting),
      "the greeting follows the device clock: \(view.greeting)")

    _ = try bridge.update(
      .profile(
        .loaded(Profile(name: "", instrument: "", iconChoice: .harp, colour: .butter))))
    let reloaded = try bridge.view().profile
    XCTAssertEqual(reloaded.icon, .harp, "the pick wins over the suggestion")
    XCTAssertTrue(reloaded.iconChosen)
    XCTAssertEqual(reloaded.suggestedIcon, .other)
    XCTAssertEqual(reloaded.greeting, "", "no name means no greeting")
  }

  /// Real-bridge wire pin for `SetUtcOffset` (#1330): the Swift serializer and
  /// the Rust deserializer must agree on the new Event variant. Semantics are
  /// pinned by core tests; a wire break here surfaces as a throw or an error
  /// in the next view read.
  func testRealBridgeSetUtcOffsetCrossesTheWire() throws {
    let bridge = LiveBridge()
    _ = try bridge.update(.startApp)

    _ = try bridge.update(.setUtcOffset(minutes: -300))

    XCTAssertNil(try bridge.view().error, "offset report should be a silent success")
  }

  /// App effects come from `notify_shell` — fire-and-forget notifications the
  /// live bridge rejects resolving, so the Store must not resolve `.app`. The
  /// stub bridge can't enforce this; pinned here against the real bridge (#882).
  func testRealBridgeAppEffectIsNeverResolved() throws {
    let bridge = LiveBridge()
    let requests = try bridge.update(
      .setSort(LibrarySort(field: .title, direction: .ascending)))
    let appRequest = try XCTUnwrap(
      requests.first { if case .app = $0.effect { return true } else { return false } },
      "setSort should emit an App (SaveLibrarySort) effect")

    XCTAssertThrowsError(try bridge.resolveEmpty(appRequest.id))
  }

  // ── Helpers ────────────────────────────────────────────────────────────

  /// Resume on the bridge's `resolve` callback, not a wall-clock `fulfillment`:
  /// a loaded CI runner starves the detached disk job and a tight
  /// ceiling flakes (#956, #861). The 30s net is a backstop, not the happy path.
  private func whenResolved(
    _ bridge: FakeBridge, _ action: () -> Void,
    file: StaticString = #filePath, line: UInt = #line
  ) async {
    let gate = ResolveGate()
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      let timeout = Task {
        try? await Task.sleep(for: .seconds(30))
        if gate.claim() {
          XCTFail("bridge never resolved within the 30s safety ceiling", file: file, line: line)
          continuation.resume()
        }
      }
      bridge.onResolve = {
        if gate.claim() {
          timeout.cancel()
          continuation.resume()
        }
      }
      action()
    }
  }
}

func emptyViewModel() throws -> ViewModel {
  try ViewModel.bincodeDeserialize(input: [UInt8](CoreFfi().view()))
}

final class FakeBridge: CoreBridge {
  var updateHandler: (Event) -> [Request] = { _ in [] }
  var resolveHandler: (UInt32) -> [Request] = { _ in [] }
  var nextViewModel: (() throws -> ViewModel)?
  var onResolve: (() -> Void)?
  /// When set, the corresponding bridge call throws — drives the Store's
  /// `guarded` failure-soft path.
  var throwOnUpdate: Error?
  var throwOnView: Error?

  private(set) var events: [Event] = []
  private(set) var persistenceResolved: [(id: UInt32, output: PersistenceOutput)] = []
  private(set) var emptyResolved: [UInt32] = []
  private(set) var viewCallCount = 0

  func update(_ event: Event) throws -> [Request] {
    events.append(event)
    if let throwOnUpdate { throw throwOnUpdate }
    return updateHandler(event)
  }

  func resolve(_ id: UInt32, persistenceOutput: PersistenceOutput) throws -> [Request] {
    persistenceResolved.append((id, persistenceOutput))
    onResolve?()
    return resolveHandler(id)
  }

  func resolveEmpty(_ id: UInt32) throws -> [Request] {
    emptyResolved.append(id)
    return []
  }

  func view() throws -> ViewModel {
    viewCallCount += 1
    if let throwOnView { throw throwOnView }
    if let nextViewModel { return try nextViewModel() }
    return try emptyViewModel()
  }
}

/// One-shot: only the first of {resolve, timeout} resumes (double-resume traps).
private final class ResolveGate {
  private let lock = NSLock()
  private var claimed = false
  func claim() -> Bool {
    lock.lock()
    defer { lock.unlock() }
    if claimed { return false }
    claimed = true
    return true
  }
}

private struct TestError: Error {}

/// An `ItemStore` that always throws — drives the failure path (#816).
private struct FailingStore: ItemStore {
  func handle(_ operation: PersistenceOperation) throws -> PersistenceOutput { throw TestError() }
}
