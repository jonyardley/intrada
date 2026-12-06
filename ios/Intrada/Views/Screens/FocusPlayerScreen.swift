import SharedTypes
import SwiftUI

/// The live, while-playing surface (the player's Focus screen). Renders the
/// core's `ActiveSessionView`; every control sends a `SessionEvent` and the core
/// drives the transition (Done on the last item → Summary). Full-screen, no
/// chrome — "the app disappears during practice".
struct FocusPlayerScreen: View {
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
        content(active)
      }
    }
    // The core's draft decides whether item complete is up, so a resume reopens it (#2137).
    .fullScreenCover(item: Binding(get: { reflectionTarget }, set: { _ in })) { target in
      if let limits = store.viewModel?.limits {
        ReflectionSheet(
          itemTitle: target.title, elapsedDisplay: target.elapsedDisplay,
          tempoTarget: target.tempoTarget, tempoRows: target.tempos, plays: target.plays,
          limits: limits, finish: target.finish,
          variations: target.variations, plannedLabel: target.plannedLabel,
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

  private func content(_ active: ActiveSessionView) -> some View {
    VStack(spacing: 0) {
      topChrome(active).fadeUp(0).zIndex(1)
      awayOffer(active)
      Spacer(minLength: IntradaSpacing.card)
      centerInfo(active).fadeUp(1)
      timer(active).fadeUp(2).padding(.top, IntradaSpacing.section)
      clickRow(active).padding(.top, IntradaSpacing.controlGap)
      Spacer(minLength: IntradaSpacing.card)
      controls(active).fadeUp(3)
    }
    .padding(.horizontal, IntradaSpacing.card)
    .padding(.top, IntradaSpacing.card)
  }

  // ── Top: session clock + position label + progress + options menu ──

  @ViewBuilder private func topChrome(_ active: ActiveSessionView) -> some View {
    let start = SessionClock.parseRFC3339(active.startedAt)
    let paused = active.pausedAt.flatMap(SessionClock.parseRFC3339)
    if let paused {
      band(active, at: paused)
    } else if let start, referenceDate == nil {
      // Anchored to the session start, not `.now`: `.now` re-phases the tick on
      // every body evaluation, so the two timers drift out of step on a screen
      // whose brief is to sit still.
      TimelineView(.periodic(from: start, by: 1)) { context in
        band(active, at: context.date)
      }
    } else {
      // A snapshot or unparsable start holds still; counting from screen appearance
      // would read as fact. The core emits start and end together, so both parse.
      band(active, at: referenceDate ?? .now)
    }
  }

  private func reading(_ active: ActiveSessionView, at date: Date) -> SessionReading? {
    SessionClock.sessionReading(startedAt: active.startedAt, endsAt: active.endsAt, at: date)
  }

  private func band(_ active: ActiveSessionView, at date: Date) -> some View {
    VStack(spacing: 0) {
      SessionOrientationBand(
        session: reading(active, at: date),
        positionLabel: positionLabel(active),
        types: active.entries.map(\.itemType),
        filled: min(Int(active.currentPosition) + 1, Int(active.totalItems)),
        parts: KeyShareClock.fills(active, at: date),
        menu: { optionsMenu })
      overLine(active, at: date)
    }
  }

  /// Held where the ring holds, at the sheet's stamp, so the two agree (#3011).
  @ViewBuilder private func overLine(_ active: ActiveSessionView, at date: Date) -> some View {
    let itemDate = active.reflection.flatMap { SessionClock.parseRFC3339($0.stoppedAt) } ?? date
    if active.keyShares.count < 2,
      let start = SessionClock.parseRFC3339(active.currentItemStartedAt),
      let over = SessionClock.overMinutes(
        elapsed: Int(itemDate.timeIntervalSince(start)), planned: active.currentPlannedDurationSecs,
        endsAt: active.endsAt)
    {
      Text("\(over) min over")
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
        .frame(maxWidth: .infinity)
        .padding(.top, IntradaSpacing.controlGap)
        .accessibilityLabel("This item, \(over) \(over == 1 ? "minute" : "minutes") over")
    }
  }

  private func positionLabel(_ active: ActiveSessionView) -> String {
    "Item \(active.currentPosition + 1) of \(active.totalItems)"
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
        .foregroundStyle(IntradaColor.inkSecondary)
        .frame(width: 28, height: 28)
    }
    .accessibilityLabel("Session options")
    .accessibilityIdentifier("player.options")
  }

  // ── Centre: item identity, the live timer ──

  private func centerInfo(_ active: ActiveSessionView) -> some View {
    VStack(spacing: IntradaSpacing.controlGap) {
      TypeBadge(kind: active.currentItemType)
      Text(active.currentItemTitle)
        .font(IntradaFont.pageTitle)
        .foregroundStyle(IntradaColor.ink)
        .multilineTextAlignment(.center)
      if let pieceTitle = active.currentRelatedPieceTitle {
        Label("Related to \(pieceTitle)", systemImage: "arrow.turn.down.right")
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.accent)
      }
      if let aim = active.currentItemIntention, !aim.isEmpty {
        Text("Aim: \(aim)")
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
          .multilineTextAlignment(.center)
      }
      if let notes = active.currentItemNotes, !notes.isEmpty {
        Text("Notes: \(notes)")
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
          .multilineTextAlignment(.center)
          .lineLimit(3)
          .truncationMode(.tail)
      }
      // Side by side where they fit: stacked, they push the header under the
      // status bar on a 6.3 inch phone (#2249).
      if active.record.lastTime == nil {
        wayChips(active)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: IntradaSpacing.controlGap) {
            wayChips(active)
            lastTimeOffer(active)
          }
          VStack(spacing: IntradaSpacing.controlGap) {
            wayChips(active)
            lastTimeOffer(active)
          }
        }
      }
    }
    .padding(.horizontal, IntradaSpacing.card)
  }

  // ── Last time on this piece (#2249) ──

  @ViewBuilder private func lastTimeOffer(_ active: ActiveSessionView) -> some View {
    if let offer = active.record.lastTime {
      OfferChip(offer.label) { playLastTime(offer) }
        .accessibilityIdentifier("player.lastTime")
        .accessibilityHint("Plays it the way you did last time")
    }
  }

  private func playLastTime(_ offer: LastTimeView) {
    store.send(
      .session(Self.lastTimeEvent(offer, now: SessionClock.nowRFC3339(), reading: tempoReading)),
      onSuccess: .impact)
  }

  static func lastTimeEvent(_ offer: LastTimeView, now: String, reading: TempoReading)
    -> SessionEvent
  {
    .switchPlay(
      entryId: offer.entryId, key: offer.key,
      variationIds: offer.variationIds, now: now, reading: reading)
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
        chip(label, muted: false) { switchingKey = true }
          .accessibilityLabel("Key")
          .accessibilityIdentifier("player.key")
          .accessibilityValue(active.keyCountLabel.map { "\(label), \($0)" } ?? label)
          .accessibilityHint("Switches to another key")
      } else if !active.currentKeyChoices.isEmpty {
        Text(label)
          .font(IntradaFont.segment)
          .foregroundStyle(IntradaColor.inkSecondary)
          .accessibilityLabel("Key, \(label)")
      }
    }
  }

  @ViewBuilder private func variationChip(_ active: ActiveSessionView) -> some View {
    if showsVariations && !active.currentVariations.isEmpty {
      chip(active.currentPlayLabel ?? "Pick a variation", muted: active.currentPlayLabel == nil) {
        switchingVariation = true
      }
      .accessibilityLabel("Variation")
      .accessibilityIdentifier("player.variation")
      .accessibilityValue(active.currentPlayLabel ?? "none picked")
      .accessibilityHint("Switches to another variation of this exercise")
    }
  }

  private func chip(_ text: String, muted: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 7) {
        Text(text)
          .font(IntradaFont.segment)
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
      .background(IntradaColor.cardFill, in: Capsule())
      .overlay(Capsule().stroke(IntradaColor.hairline, lineWidth: 1))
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
  @ViewBuilder private func timer(_ active: ActiveSessionView) -> some View {
    if let start = SessionClock.parseRFC3339(active.currentItemStartedAt) {
      timerRing(active, start: start)
    }
  }

  @ViewBuilder private func timerRing(_ active: ActiveSessionView, start: Date) -> some View {
    if let held = SessionClock.heldAt(
      stoppedAt: active.reflection?.stoppedAt ?? active.pausedAt, reference: referenceDate)
    {
      timerBody(active, start: start, at: held)
    } else {
      TimelineView(.periodic(from: start, by: 1)) { context in
        timerBody(active, start: start, at: context.date)
      }
    }
  }

  @ViewBuilder private func timerBody(_ active: ActiveSessionView, start: Date, at date: Date)
    -> some View
  {
    if active.keyShares.count > 1, let index = active.keyShares.firstIndex(where: \.current),
      let secs = KeyShareClock.currentSecs(active, at: date)
    {
      KeyRing(
        fills: KeyShareClock.fills(active, at: date), current: index,
        keyName: active.keyShares[index].label, countLabel: active.keyCountLabel, elapsed: secs,
        share: Int(active.keyShares[index].shareSecs))
    } else {
      TimerRing(
        elapsed: Int(date.timeIntervalSince(start)),
        planned: active.currentPlannedDurationSecs.map(Int.init), size: 200)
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

  private func controls(_ active: ActiveSessionView) -> some View {
    VStack(spacing: IntradaSpacing.section) {
      pauseButton(active)
      moveOn(active)
    }
    .padding(.bottom, IntradaSpacing.card)
  }

  private func nextKeyShare(_ active: ActiveSessionView) -> KeyShareView? {
    guard let next = active.nextKeyShare else { return nil }
    let index = Int(clamping: next)
    return active.keyShares.indices.contains(index) ? active.keyShares[index] : nil
  }

  @ViewBuilder private func moveOn(_ active: ActiveSessionView) -> some View {
    let start = active.keyStartedAt.flatMap(SessionClock.parseRFC3339)
    if let held = SessionClock.heldAt(stoppedAt: active.pausedAt, reference: referenceDate) {
      moveOnCard(active, at: held)
    } else if let start, !active.keyShares.isEmpty {
      TimelineView(.periodic(from: start, by: 1)) { context in
        moveOnCard(active, at: context.date)
      }
    } else {
      moveOnCard(active, at: .now)
    }
  }

  @ViewBuilder private func moveOnCard(_ active: ActiveSessionView, at date: Date) -> some View {
    let used = KeyShareClock.currentUsed(active, at: date)
    if let next = nextKeyShare(active) {
      MoveOnCard(
        caption: used ? "Time for the next key" : "Next key", name: next.label, timeUp: used
      ) {
        _ = switchPlay(active, key: next.key, variationIds: active.currentVariationIds)
      }
      .accessibilityIdentifier("player.moveOn")
    } else {
      MoveOnCard(
        caption: active.nextItemTitle == nil
          ? "Finish session" : used ? "Time for the next item" : "Next item",
        name: active.nextItemTitle, timeUp: used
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
      // Pausing over the offer would bury it: only the last time away is offered (#1000).
      .disabled(!active.canPause || offerShowing(active))
      .accessibilityIdentifier("player.pause")
    }
  }

  // ── Time away (#2306) ──

  private func offerShowing(_ active: ActiveSessionView) -> Bool {
    active.record.awayOffer.map { keptAway != $0.label } ?? false
  }

  @ViewBuilder private func awayOffer(_ active: ActiveSessionView) -> some View {
    if let offer = active.record.awayOffer, offerShowing(active) {
      AwayOfferBanner(
        label: offer.label,
        onLeaveOut: { store.send(.session(.leaveAwayOut)) },
        onKeep: { withAnimation { keptAway = offer.label } }
      )
      .padding(.top, IntradaSpacing.controlGap)
      .transition(.opacity)
    }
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
    let plannedLabel: String?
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
      variations: active.currentVariations, plannedLabel: entry.plannedLabel)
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

/// Calm circular timer ring — elapsed time centred, planned arc swept clockwise.
/// Static (no pulse/glow): the player surface should sit still while practice runs.
private struct TimerRing: View {
  let elapsed: Int
  let planned: Int?
  /// Smaller while the move-on offer needs the room, as in the design pass (#2315).
  let size: CGFloat

  private var fraction: Double {
    guard let planned, planned > 0 else { return 0 }
    return min(Double(elapsed) / Double(planned), 1)
  }

  var body: some View {
    ZStack {
      // The 200 box is the price of the resident counter (T19); the ring had
      // the most slack. The time stays centred at full size.
      ZStack {
        Circle().stroke(IntradaColor.track, lineWidth: 10)
        if planned != nil {
          Circle()
            .trim(from: 0, to: fraction)
            .stroke(
              IntradaColor.ink,
              style: StrokeStyle(lineWidth: 10, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
        }
      }
      .padding(18)
      VStack(spacing: IntradaSpacing.xSmall) {
        Text(SessionClock.clockDisplay(elapsed))
          .font(IntradaFont.timer(size < 200 ? 40 : 48))
          .monospacedDigit()
          .foregroundStyle(IntradaColor.ink)
        if let planned {
          Text("of \(SessionClock.clockDisplay(planned))")
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
    }
    .frame(width: size, height: size)
    .accessibilityElement(children: .ignore)
    // Named for the item rather than just "Elapsed": the orientation band now
    // carries a session timer too, so an unqualified label reads as either (T19).
    .accessibilityLabel("This item")
    .accessibilityValue(
      planned == nil
        ? SessionClock.clockDisplay(elapsed)
        : "\(SessionClock.clockDisplay(elapsed)) of \(SessionClock.clockDisplay(planned ?? 0))"
    )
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
