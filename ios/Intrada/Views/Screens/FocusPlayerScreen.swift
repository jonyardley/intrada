import SharedTypes
import SwiftUI

/// The live, while-playing surface (the player's Focus screen). Renders the
/// core's `ActiveSessionView`; every control sends a `SessionEvent` and the core
/// drives the transition (Done on the last item → Summary). Full-screen, no
/// chrome — "the app disappears during practice".
struct FocusPlayerScreen: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.screenWakeLock) private var wakeLock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.showsVariations) private var showsVariations

  // Snapshots inject a fixed instant so the timer is deterministic; production
  // passes nil and the timer ticks off the wall clock (mirrors PracticeScreen).
  private let referenceDate: Date?

  init(referenceDate: Date? = nil) { self.referenceDate = referenceDate }

  /// Shown in the sheet, not the banner behind it (#2009); cleared when the core closes the sheet.
  @State private var reflectionRefusal: String?
  @State private var backRefusal: String?
  @State private var click = ClickController()
  @State private var configuringClick = false
  @State private var switchingVariation = false
  @State private var switchingKey = false
  /// The away offer the musician waved off, so it stays gone until the next time away.
  @State private var keptAway: String?
  @State private var clickBeforePause = false

  private var active: ActiveSessionView? { store.viewModel?.activeSession }

  /// What the click is doing right now, sent with every event that closes a
  /// play so the core stamps the tempo on the play it was played on (#1761).
  private var tempoReading: TempoReading {
    TempoReading(
      bpm: UInt16(clamping: click.bpm), clickSounding: click.isRunning, click: click.clickState)
  }

  var body: some View {
    ZStack {
      RadialGradient.playerPaper.ignoresSafeArea()
      if let active {
        GeometryReader { screen in
          content(
            active,
            size: PlayerClockSize(
              screenHeight: screen.size.height + screen.safeAreaInsets.top
                + screen.safeAreaInsets.bottom))
        }
        .padding(.horizontal, IntradaSpacing.card)
      }
    }
    // The core's draft decides whether item complete is up, so a resume reopens it (#2137).
    .fullScreenCover(item: Binding(get: { reflectionTarget }, set: { _ in })) { target in
      if let limits = store.viewModel?.limits {
        ReflectionSheet(
          itemTitle: target.title, elapsedDisplay: target.elapsedDisplay,
          tempoTarget: target.tempoTarget, tempoRows: target.tempos, plays: target.plays,
          limits: limits, finish: target.finish,
          variations: target.variations,
          finishOnTime: active?.reflection?.finishOnTime,
          onFinishOnTime: { store.send(.session(.setFinishOnTime(on: $0))) },
          refusal: reflectionRefusal, backRefusal: backRefusal, seed: target.seed,
          onSave: { answers in handleReflection(answers) },
          onSkip: { handleSkipRating(target) },
          onBack: { handleBackToItem() },
          onDraft: { answers in store.send(.session(.updateReflectionDraft(answers: answers))) },
          onKeyDraft: { answers in
            store.sendFromSheet(.session(.updateReflectionDraft(answers: answers)))
          }
        )
        .presentationBackground(IntradaColor.paperTop)
      }
    }
    .sheet(isPresented: $configuringClick, onDismiss: recordTempoChange) {
      if let limits = store.viewModel?.limits {
        ClickSheet(click: click, bpm: click.bpm, limits: limits)
      }
    }
    .sheet(isPresented: $switchingVariation) {
      if showsVariations, let active {
        VariationPickerSheet(
          itemTitle: active.currentItemTitle,
          currentVariations: active.currentVariations,
          currentVariationId: active.currentVariationIds.first,
          onPick: { switchPlay(active, key: active.currentKey, variationIds: [$0]) })
      }
    }
    .sheet(isPresented: $switchingKey) {
      if let active {
        KeyPickerSheet(
          itemTitle: active.currentItemTitle, choices: active.currentKeyChoices,
          current: active.currentKey,
          onPick: { switchPlay(active, key: $0, variationIds: active.currentVariationIds) })
      }
    }
    .task { reseedClick() }
    .onChange(of: active?.reflection == nil) { _, closed in
      if closed {
        reflectionRefusal = nil
        backRefusal = nil
      }
    }
    .onChange(of: active?.currentPosition) { _, _ in reseedClick() }
    // `initial: true` is what takes the hold for a session started in the
    // foreground, where the phase never changes (#1513).
    .onChange(of: scenePhase, initial: true) { _, phase in
      wakeLock.update(sessionActive: active != nil, phase: phase)
      if phase == .active { click.enteredForeground() } else { click.enteredBackground() }
      recordAway(phase)
    }
    .onDisappear {
      click.dispose()
      wakeLock.release()
    }
  }

  private func reseedClick() {
    guard let active, let limits = store.viewModel?.limits else {
      click.stop()
      return
    }
    click.reseed(from: active, limits: limits)
  }

  /// The gaps follow the phone, never the item, so the clock stays put from item to item.
  private func content(_ active: ActiveSessionView, size: PlayerClockSize) -> some View {
    VStack(spacing: 0) {
      band(active).fadeUp(0).zIndex(1)
      PlayerWords(text: PlayerItemText(active)) { wayChips(active) }
        .padding(.vertical, IntradaSpacing.controlGap)
        .frame(maxHeight: .infinity)
        .fadeUp(1)
      timer(active, size: size).fadeUp(2)
      clickRow(active).padding(.top, size.metronomeGap)
      controls(active, gap: size.controlGap).fadeUp(3)
    }
  }

  // ── One tick for every clock on the screen ──

  /// Holds at `stoppedAt` or a snapshot's instant, else ticks from `start`, not
  /// `.now`: that re-phases on every body evaluation, so the clocks would drift apart.
  @ViewBuilder private func ticking<Clock: View>(
    from start: Date?, stoppedAt: String?, @ViewBuilder clock: @escaping (Date) -> Clock
  ) -> some View {
    if let held = SessionClock.heldAt(stoppedAt: stoppedAt, reference: referenceDate) {
      clock(held)
    } else if let start {
      TimelineView(.periodic(from: AppClock.realTime(atApp: start), by: 1)) { context in
        clock(AppClock.appTime(atReal: context.date))
      }
    } else {
      clock(AppClock.now)
    }
  }

  /// The key's highlight and the card's change on the same tick.
  private func tickingWithKey<Clock: View>(
    _ active: ActiveSessionView, @ViewBuilder clock: @escaping (_ timeUp: Bool) -> Clock
  ) -> some View {
    let start = active.keyShares.isEmpty ? nil : active.keyStartedAt
    return ticking(
      from: start.flatMap(SessionClock.parseRFC3339), stoppedAt: active.pausedAt
    ) { clock(KeyShareClock.currentUsed(active, at: $0)) }
  }

  // ── Top: position, session time and the options menu, over the strip ──

  private func band(_ active: ActiveSessionView) -> some View {
    ticking(from: SessionClock.parseRFC3339(active.startedAt), stoppedAt: active.pausedAt) { date in
      SessionOrientationBand(
        session: SessionClock.sessionReading(
          startedAt: active.startedAt, endsAt: active.endsAt, at: date),
        item: min(Int(active.currentPosition) + 1, Int(active.totalItems)),
        types: active.entries.map(\.itemType),
        parts: KeyShareClock.fills(active, at: date),
        menu: { optionsMenu })
    }
  }

  private var optionsMenu: some View {
    Menu {
      if active?.canGoBack == true {
        Button {
          store.send(.session(.goBack(now: SessionClock.nowRFC3339(), reading: tempoReading)))
        } label: {
          Label("Go back", systemImage: "backward.end")
        }
        .accessibilityIdentifier("player.goBack")
      }
      Button {
        store.send(.session(.skipItem(now: SessionClock.nowRFC3339())))
      } label: {
        Label("Skip this item", systemImage: "forward.end")
      }
      Button(role: .destructive) {
        store.send(
          .session(.endSessionEarly(now: SessionClock.nowRFC3339(), reading: tempoReading)))
      } label: {
        Label("End session early", systemImage: "stop.circle")
      }
    } label: {
      Image(systemName: "ellipsis")
        .iconSize(.control)
        .foregroundStyle(IntradaColor.ink)
        .frame(width: 44, height: 44, alignment: .trailing)
        .contentShape(Rectangle())
    }
    .accessibilityLabel("Session options")
    .accessibilityIdentifier("player.options")
  }

  // ── The key and variation being practised right now (#1739 decision 6, #2788) ──

  /// Side by side only when both show, so an empty row adds no spacing; long
  /// labels stack rather than squeeze.
  @ViewBuilder private func wayChips(_ active: ActiveSessionView) -> some View {
    if showsVariations && active.currentKeyLabel != nil && !active.currentVariations.isEmpty {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: IntradaSpacing.controlGap) {
          keyChip(active)
          variationChip(active)
        }
        VStack(spacing: IntradaSpacing.controlGap) {
          keyChip(active)
          variationChip(active)
        }
      }
    } else {
      keyChip(active)
      variationChip(active)
    }
  }

  /// One key reads as its name; two or more open the picker.
  @ViewBuilder private func keyChip(_ active: ActiveSessionView) -> some View {
    if let label = active.currentKeyLabel {
      if active.currentKeyChoices.count > 1 {
        tickingWithKey(active) { timeUp in
          PlayerKeyControl(key: label, countLabel: active.keyCountLabel, highlighted: !timeUp) {
            switchingKey = true
          }
        }
      } else if !active.currentKeyChoices.isEmpty {
        KeyText.text("Key \(label)", .segment)
          .foregroundStyle(IntradaColor.inkSecondary)
          .accessibilityLabel("Key, \(label)")
      }
    }
  }

  @ViewBuilder private func variationChip(_ active: ActiveSessionView) -> some View {
    if showsVariations && !active.currentVariations.isEmpty {
      chip(
        KeyText.text(active.currentPlayLabel ?? "Pick a variation", .segment),
        muted: active.currentPlayLabel == nil
      ) {
        switchingVariation = true
      }
      .accessibilityLabel("Variation")
      .accessibilityIdentifier("player.variation")
      .accessibilityValue(active.currentPlayLabel ?? "none picked")
      .accessibilityHint("Switches to another variation of this exercise")
    }
  }

  private func chip(_ text: Text, muted: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 7) {
        text
          .foregroundStyle(muted ? IntradaColor.inkSecondary : IntradaColor.ink)
          // A variation named "2nd inversion" shrinks rather than
          // ellipsising, as the click's readout does (T19).
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Image(systemName: "chevron.down")
          .font(IntradaFont.small.weight(.semibold))
          .foregroundStyle(IntradaColor.inkSecondary)
      }
      .padding(.horizontal, 14)
      .frame(minHeight: 44)
      .background(IntradaColor.cardFill, in: Capsule(style: .circular))
      .overlay {
        Capsule(style: .circular).strokeBorder(IntradaColor.hairline, lineWidth: 1)
      }
      .cardShadow()
    }
    .buttonStyle(PressRebound())
  }

  /// False when the core refused the switch (the per-entry cap, or a variation
  /// that has since been deleted), so the picker stays up beside the banner.
  private func switchPlay(_ active: ActiveSessionView, key: Key?, variationIds: [String]) -> Bool {
    let pos = Int(active.currentPosition)
    guard active.entries.indices.contains(pos) else { return false }
    return store.sendAccepted(
      .session(
        .switchPlay(
          entryId: active.entries[pos].id, key: key, variationIds: variationIds,
          now: SessionClock.nowRFC3339(), reading: tempoReading)))
  }

  // An anchor that will not parse draws no ring rather than counting from when
  // the screen appeared (#1942).
  @ViewBuilder private func timer(_ active: ActiveSessionView, size: PlayerClockSize) -> some View {
    if let start = SessionClock.parseRFC3339(active.currentItemStartedAt) {
      ticking(from: start, stoppedAt: active.reflection?.stoppedAt ?? active.pausedAt) { date in
        ring(active, size: size, elapsed: Int(date.timeIntervalSince(start)), at: date)
      }
    }
  }

  @ViewBuilder private func ring(
    _ active: ActiveSessionView, size: PlayerClockSize, elapsed: Int, at date: Date
  ) -> some View {
    if active.keyShares.count > 1, let index = active.keyShares.firstIndex(where: \.current),
      let secs = KeyShareClock.currentSecs(active, at: date)
    {
      KeyRing(
        size: size, fills: KeyShareClock.fills(active, at: date), current: index,
        keyName: active.keyShares[index].label, countLabel: active.keyCountLabel, elapsed: secs,
        planned: Int(active.keyShares[index].shareSecs))
    } else {
      KeyRing(
        size: size, elapsed: elapsed, planned: active.currentPlannedDurationSecs.map(Int.init),
        overMinutes: active.keyShares.count > 1
          ? nil
          : SessionClock.overMinutes(
            elapsed: elapsed, planned: active.currentPlannedDurationSecs, endsAt: active.endsAt))
    }
  }

  // A marking with no BPM, or one outside the click's range, names the click instead (#1942).
  private func clickRow(_ active: ActiveSessionView) -> some View {
    let animated = referenceDate == nil && !reduceMotion
    return ClickControl(
      bpm: click.bpm, metre: click.metre, step: click.tempoStep, band: click.band,
      isRunning: click.isRunning,
      unavailable: click.unavailable,
      atSeededTempo: click.isAtSeededTempo,
      marking: click.soundsTarget ? active.currentItemTempoMarking : nil,
      sounding: click.sounding,
      currentBeat: animated ? { click.currentBeat() } : nil,
      onToggle: {
        click.toggle()
        recordTempoChange()
      },
      onStep: {
        click.step(by: $0)
        recordTempoChange()
      },
      onDragChange: {
        click.setBpm($0)
        recordTempoChange()
      },
      onSettings: { configuringClick = true })
  }

  /// The core keeps the tempo once it settles, so a drag sends each value it commits (#2107).
  private func recordTempoChange() {
    store.send(.session(.tempoChanged(now: SessionClock.nowRFC3339(), reading: tempoReading)))
  }

  // ── Bottom: pause, then the card that moves on (#3010) ──

  private func controls(_ active: ActiveSessionView, gap: CGFloat) -> some View {
    VStack(spacing: gap) {
      // Pausing over the offer would bury it, so the offer stands in its place: only
      // the last time away is offered (#1000).
      Group {
        if let offer = active.record.awayOffer, keptAway != offer.label {
          awayOffer(offer)
        } else {
          pauseButton(active)
        }
      }
      .frame(minHeight: 78)
      tickingWithKey(active) { moveOnCard(active, timeUp: $0) }
    }
    .padding(.top, gap)
    .padding(.bottom, IntradaSpacing.card)
  }

  private func nextKeyShare(_ active: ActiveSessionView) -> KeyShareView? {
    guard let next = active.nextKeyShare else { return nil }
    let index = Int(clamping: next)
    return active.keyShares.indices.contains(index) ? active.keyShares[index] : nil
  }

  @ViewBuilder private func moveOnCard(_ active: ActiveSessionView, timeUp: Bool) -> some View {
    if let next = nextKeyShare(active) {
      MoveOnCard(
        caption: timeUp ? "Time for the next key" : "Next key", name: next.label, timeUp: timeUp
      ) {
        _ = switchPlay(active, key: next.key, variationIds: active.currentVariationIds)
      }
      .accessibilityIdentifier("player.moveOn")
    } else {
      MoveOnCard(
        caption: active.nextItemTitle == nil
          ? "Finish session" : timeUp ? "Time for the next item" : "Next item",
        name: active.nextItemTitle, timeUp: timeUp
      ) {
        presentReflection(active)
      }
      .accessibilityIdentifier("player.advance")
    }
  }

  @ViewBuilder private func pauseButton(_ active: ActiveSessionView) -> some View {
    if active.pausedAt != nil {
      TransportButton(systemImage: "play.fill", label: "Resume") {
        store.send(.session(.resume(at: SessionClock.nowRFC3339())))
        if clickBeforePause {
          click.start()
          recordTempoChange()
        }
        clickBeforePause = false
      }
      .accessibilityIdentifier("player.pause")
    } else {
      TransportButton(systemImage: "pause.fill", label: "Pause") {
        store.send(.session(.pause(at: SessionClock.nowRFC3339())))
        guard store.viewModel?.activeSession?.pausedAt != nil else { return }
        clickBeforePause = click.isRunning
        if clickBeforePause {
          click.stop()
          recordTempoChange()
        }
      }
      .disabled(!active.canPause)
      .accessibilityIdentifier("player.pause")
    }
  }

  // ── Time away (#2306) ──

  private func awayOffer(_ offer: AwayOfferView) -> some View {
    AwayOfferBanner(
      label: offer.label,
      onLeaveOut: { store.send(.session(.leaveAwayOut)) },
      onKeep: { withAnimation { keptAway = offer.label } }
    )
    .transition(.opacity)
  }

  private func recordAway(_ phase: ScenePhase) {
    guard active != nil else { return }
    let now = SessionClock.nowRFC3339()
    switch phase {
    case .background:
      keptAway = nil
      store.send(.session(.wentAway(at: now)))
    case .active:
      store.send(.session(.cameBack(at: now)))
    default:
      break
    }
  }

  // ── Reflection at hand-off ───────────────────────────────────────────

  private struct ReflectionTarget: Identifiable {
    let id: String  // the current entry's ulid
    let title: String
    let elapsedDisplay: String
    let tempoTarget: String?
    /// The click at the stamp, kept in the draft; Skip sends it again with `NextItem` (#2137).
    let reading: TempoReading
    let tempos: [ReflectionTempoView]
    /// What was played, oldest first, one row per variation (#1739). The last
    /// is the play still open at the moment the item ended, which `NextItem`
    /// then closes.
    let plays: [ReflectionPlay]
    let seed: ReflectionAnswers
    let finish: FinishSheetView?
    let variations: [PickerVariationView]
  }

  private var reflectionTarget: ReflectionTarget? {
    guard let active, let draft = active.reflection,
      active.entries.indices.contains(Int(active.currentPosition))
    else { return nil }
    let entry = active.entries[Int(active.currentPosition)]
    return ReflectionTarget(
      id: entry.id, title: active.currentItemTitle,
      elapsedDisplay: SessionClock.clockDisplay(Int(clamping: draft.elapsedSecs)),
      tempoTarget: ReflectionSheet.tempoTarget(for: active), reading: draft.reading,
      tempos: draft.tempos, plays: ReflectionPlay.rows(entry.plays), seed: draft.answers,
      finish: active.record.finish,
      variations: active.currentVariations)
  }

  private func presentReflection(_ active: ActiveSessionView) {
    let pos = Int(active.currentPosition)
    // Read before stop() below, or every hand-off would read as silent.
    let reading = tempoReading
    guard active.entries.indices.contains(pos) else {
      let now = SessionClock.nowRFC3339()
      store.send(.session(.nextItem(now: now, nextItemStartedAt: now, reading: reading)))
      return
    }
    // The item is over; a click ticking through the rating is keeping time for
    // nothing.
    click.stop()
    // Stamps the open play's real seconds and tempo ahead of the terminal
    // transition, so the sheet's rows can tell which ones the core is about to
    // discard (#1758), and opens the draft that puts the sheet up.
    store.send(.session(.prepareReflection(now: SessionClock.nowRFC3339(), reading: reading)))
  }

  // A fresh nextItemStartedAt, so the sheet's dwell is not practice on the next item (#1758).
  private func handleReflection(_ answers: ReflectionAnswers) {
    let accepted = store.sendAccepted(
      .session(
        .submitReflection(nextItemStartedAt: SessionClock.nowRFC3339(), answers: answers)))
    if !accepted { refuse() }
  }

  private func handleSkipRating(_ target: ReflectionTarget) {
    let now = SessionClock.nowRFC3339()
    let accepted = store.sendAccepted(
      .session(.nextItem(now: now, nextItemStartedAt: now, reading: target.reading)))
    if !accepted { refuse() }
  }

  private func handleBackToItem() {
    withAnimation {
      reflectionRefusal = nil
      backRefusal = nil
    }
    let accepted = store.sendAccepted(
      .session(.resumeFromReflection(now: SessionClock.nowRFC3339())))
    if accepted { return }
    let message = ReflectionHandoff.backRefusalMessage(halted: store.halted)
    withAnimation { backRefusal = message }
    store.send(.clearError)
    Haptic.error.play()
    UIAccessibility.post(notification: .announcement, argument: "Error: \(message)")
  }

  /// Cleared from the core so it does not also wait on the banner behind the sheet (#2009).
  private func refuse() {
    let message = ReflectionHandoff.refusalMessage(
      halted: store.halted, error: store.viewModel?.error)
    withAnimation { reflectionRefusal = message }
    store.send(.clearError)
    Haptic.error.play()
    UIAccessibility.post(notification: .announcement, argument: "Error: \(message)")
  }
}

#if DEBUG
  #Preview("Untouched") {
    FocusPlayerScreen().environment(Store.previewActive)
  }

  #Preview("Variations") {
    FocusPlayerScreen().environment(Store.previewActiveVariations)
  }
#endif
