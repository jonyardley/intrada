#if DEBUG
  import SharedTypes
  import SwiftUI

  // ── Three ways the player makes room when it is full (#3213); deleted at the build ──

  enum PlayerClockLayout: CaseIterable {
    /// The clock and buttons keep their place; the notes fold into one line that opens a sheet.
    case notesFold
    /// Pause sits beside the card that moves on, and the words take the row it leaves.
    case oneRowOfButtons
    /// The clock and buttons keep their place; the words scroll above them.
    case wordsScroll
  }

  /// Three fixed sizes chosen by the height the phone offers, so the clock never
  /// changes size between items. The small one is the size the app ships today.
  enum PlayerClockSize {
    case large, medium, small

    init(height: CGFloat) {
      self = height >= 740 ? .large : height >= 690 ? .medium : .small
    }

    var ring: CGFloat {
      switch self {
      case .large: 206
      case .medium: 190
      case .small: 174
      }
    }

    var digits: CGFloat {
      switch self {
      case .large: 56
      case .medium: 52
      case .small: 48
      }
    }

    /// From the digits to the lines above and below them.
    var lineGap: CGFloat {
      switch self {
      case .large: KeyRingLayout.centreGap
      case .medium: 19
      case .small: 17
      }
    }

    var controlGap: CGFloat { self == .small ? IntradaSpacing.cardCompact : IntradaSpacing.section }
    var metronomeGap: CGFloat {
      switch self {
      case .large: IntradaSpacing.card
      case .medium: IntradaSpacing.cardCompact
      case .small: IntradaSpacing.controlGap
      }
    }
  }

  struct PlayerClockSketch: View {
    @HotReload private var hotReload
    let layout: PlayerClockLayout
    let active: ActiveSessionView

    @Environment(\.showsVariations) private var showsVariations
    @State private var readingNotes = false

    private let date = ActiveSessionView.previewReferenceDate

    var body: some View {
      ZStack {
        IntradaColor.paperTop.ignoresSafeArea()
        GeometryReader { screen in
          content(PlayerClockSize(height: screen.size.height))
        }
        .padding(.horizontal, IntradaSpacing.card)
      }
      .sheet(isPresented: $readingNotes) { PlayerNotesSketchSheet(active: active) }
    }

    /// The gaps follow the phone, never the item, so the clock stays put from item to item.
    private func content(_ size: PlayerClockSize) -> some View {
      VStack(spacing: 0) {
        band
        if layout == .oneRowOfButtons {
          awayBanner.padding(.top, IntradaSpacing.controlGap)
        }
        words
          .padding(.vertical, IntradaSpacing.controlGap)
          .frame(maxHeight: .infinity)
        ring(size)
        metronome.padding(.top, size.metronomeGap)
        controls(gap: size.controlGap)
      }
    }

    // ── Position, session time and the menu on one line ──

    private var band: some View {
      VStack(spacing: IntradaSpacing.xSmall) {
        HStack(spacing: IntradaSpacing.controlGap) {
          HStack(spacing: IntradaSpacing.xSmall) {
            Text("Item \(active.currentPosition + 1)").foregroundStyle(IntradaColor.ink)
            Text("of \(active.totalItems)").foregroundStyle(IntradaColor.inkSecondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          sessionTime.layoutPriority(1)
          Image(systemName: "ellipsis")
            .iconSize(.control)
            .foregroundStyle(IntradaColor.ink)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
        }
        .font(IntradaFont.segment)
        .monospacedDigit()
        .lineLimit(1)
        SegmentedProgress(
          types: active.entries.map(\.itemType), filled: Int(active.currentPosition) + 1,
          parts: KeyShareClock.fills(active, at: date))
      }
    }

    @ViewBuilder private var sessionTime: some View {
      if let session = SessionClock.sessionReading(
        startedAt: active.startedAt, endsAt: active.endsAt, at: date)
      {
        HStack(spacing: IntradaSpacing.small) {
          Text("Session").foregroundStyle(IntradaColor.inkSecondary)
          Text(session.display).foregroundStyle(IntradaColor.ink)
        }
      }
    }

    @ViewBuilder private var awayBanner: some View {
      if let offer = active.record.awayOffer {
        AwayOfferBanner(label: offer.label, onLeaveOut: {}, onKeep: {})
      }
    }

    // ── The words: what is being played, then its key and variation ──

    private enum Detail { case all, notesFolded, folded }

    @ViewBuilder private var words: some View {
      switch layout {
      case .notesFold:
        ViewThatFits(in: .vertical) {
          wordsAndChips(.all)
          wordsAndChips(.notesFolded)
          wordsAndChips(.folded)
          wordsAndChips(.folded, title: IntradaFont.title)
        }
      case .oneRowOfButtons:
        ViewThatFits(in: .vertical) {
          wordsAndChips(.all)
          wordsAndChips(.notesFolded)
          wordsAndChips(.folded)
          wordsAndChips(.folded, title: IntradaFont.title)
        }
      case .wordsScroll:
        VStack(spacing: IntradaSpacing.controlGap) {
          ViewThatFits(in: .vertical) {
            heading(.all)
            ScrollView { heading(.all).padding(.bottom, IntradaSpacing.section) }
              .mask(alignment: .bottom) { scrollFade }
          }
          wayChips
        }
      }
    }

    private var scrollFade: some View {
      VStack(spacing: 0) {
        Rectangle()
        LinearGradient(colors: [IntradaColor.ink, .clear], startPoint: .top, endPoint: .bottom)
          .frame(height: 28)
      }
    }

    private func wordsAndChips(_ detail: Detail, title: Font = IntradaFont.pageTitle) -> some View {
      VStack(spacing: IntradaSpacing.controlGap) {
        heading(detail, title: title)
        wayChips
      }
    }

    @ViewBuilder private func heading(_ detail: Detail, title: Font = IntradaFont.pageTitle)
      -> some View
    {
      if detail == .folded && hasNotes {
        Button {
          readingNotes = true
        } label: {
          VStack(spacing: IntradaSpacing.xxSmall) {
            titleText(title)
            HStack(spacing: IntradaSpacing.xSmall) {
              Text("\(kind),").font(IntradaFont.segment)
                .foregroundStyle(IntradaColor.inkSecondary)
              opensNotes("aim and notes")
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(PressRebound())
      } else {
        VStack(spacing: IntradaSpacing.xSmall) {
          titleText(title)
          Text(kindAndPiece).font(IntradaFont.segment).foregroundStyle(IntradaColor.ink)
          if let aim = active.currentItemIntention {
            detailText("Aim: \(aim)")
          }
          if let notes = active.currentItemNotes {
            if detail == .notesFolded {
              Button {
                readingNotes = true
              } label: {
                opensNotes("Notes").contentShape(Rectangle().inset(by: -IntradaSpacing.cardCompact))
              }
            } else {
              detailText("Notes: \(notes)").lineLimit(3)
            }
          }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
      }
    }

    private func titleText(_ font: Font) -> some View {
      Text(active.currentItemTitle)
        .font(font)
        .foregroundStyle(IntradaColor.ink)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func detailText(_ text: String) -> some View {
      Text(text)
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func opensNotes(_ text: String) -> some View {
      HStack(spacing: IntradaSpacing.xSmall) {
        Text(text).font(IntradaFont.segment)
        Image(systemName: "chevron.right").iconSize(.caption)
      }
      .foregroundStyle(IntradaColor.ink)
    }

    private var hasNotes: Bool {
      active.currentItemIntention != nil || active.currentItemNotes != nil
    }

    private var kind: String { active.currentItemType == .piece ? "Piece" : "Exercise" }

    private var kindAndPiece: String {
      active.currentRelatedPieceTitle.map { "\(kind), for \($0)" } ?? kind
    }

    // ── Key and variation, the key highlighted until its time is up ──

    private var timeUp: Bool { KeyShareClock.currentUsed(active, at: date) }

    @ViewBuilder private var wayChips: some View {
      ViewThatFits(in: .horizontal) {
        chipRow(namesKey: true)
        chipRow(namesKey: false)
      }
    }

    private func chipRow(namesKey: Bool) -> some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        if let key = active.currentKeyLabel {
          if active.currentKeyChoices.count > 1 {
            PlayerKeyChip(key: key, namesKey: namesKey, highlighted: !timeUp)
          } else {
            KeyText.text("Key \(key)", .segment).foregroundStyle(IntradaColor.inkSecondary)
          }
        }
        if showsVariations, let variation = active.currentPlayLabel {
          PlayerChip(highlighted: false) { KeyText.text(variation, .segment) }
        }
      }
    }

    // ── The clock ──

    private var over: Int? {
      guard active.keyShares.count < 2 else { return nil }
      return SessionClock.overMinutes(
        elapsed: itemSecs, planned: active.currentPlannedDurationSecs, endsAt: active.endsAt)
    }

    private var itemSecs: Int {
      SessionClock.parseRFC3339(active.currentItemStartedAt)
        .map { Int(date.timeIntervalSince($0)) } ?? 0
    }

    @ViewBuilder private func ring(_ size: PlayerClockSize) -> some View {
      if let index = active.keyShares.firstIndex(where: \.current),
        let secs = KeyShareClock.currentSecs(active, at: date)
      {
        PlayerRingSketch(
          size: size, fills: KeyShareClock.fills(active, at: date), current: index, elapsed: secs,
          planned: Int(active.keyShares[index].shareSecs), countLabel: active.keyCountLabel)
      } else {
        PlayerRingSketch(
          size: size, elapsed: itemSecs, planned: active.currentPlannedDurationSecs.map(Int.init),
          overLabel: over.map { "\($0) min over" })
      }
    }

    // ── Metronome, pause and the card that moves on ──

    private var metronome: some View {
      ClickControl(
        bpm: Int(active.clickSeedBpm), step: LimitsView.preview.clickStep,
        band: LimitsView.preview.clickBand(unit: 4), isRunning: false,
        unavailable: false, atSeededTempo: true, marking: active.currentItemTempoMarking,
        onToggle: {}, onStep: { _ in }, onDragChange: { _ in }
      )
      .environment(\.marker, IntradaColor.cardFill)
    }

    @ViewBuilder private func controls(gap: CGFloat) -> some View {
      if layout == .oneRowOfButtons {
        HStack(spacing: IntradaSpacing.cardCompact) {
          pause
          moveOn
        }
        .padding(.top, IntradaSpacing.card)
        .padding(.bottom, IntradaSpacing.card)
      } else {
        VStack(spacing: gap) {
          pauseOrAway.frame(height: 78)
          moveOn
        }
        .padding(.top, gap)
        .padding(.bottom, IntradaSpacing.card)
      }
    }

    /// Pause cannot be pressed while the question is up (#1000), so the question takes its place.
    @ViewBuilder private var pauseOrAway: some View {
      if active.record.awayOffer != nil { awayBanner } else { pause }
    }

    private var pause: some View {
      TransportButton(systemImage: "pause.fill", label: "Pause") {}
        .disabled(active.record.awayOffer != nil)
    }

    private var moveOn: some View {
      let next = active.nextKeyShare.map { active.keyShares[Int($0)].label }
      let noun = next == nil ? "item" : "key"
      return MoveOnCard(
        caption: timeUp ? "Time for the next \(noun)" : "Next \(noun)",
        name: next ?? active.nextItemTitle, timeUp: timeUp
      ) {}
      .fixedSize(horizontal: false, vertical: true)
    }
  }

  // ── Parts ──

  private struct PlayerChip<Label: View>: View {
    @HotReload private var hotReload
    let highlighted: Bool
    @ViewBuilder let label: () -> Label
    @Environment(\.marker) private var marker

    var body: some View {
      HStack(spacing: IntradaSpacing.controlGap) {
        label().lineLimit(1)
        Image(systemName: "chevron.down").iconSize(.caption)
      }
      .foregroundStyle(IntradaColor.ink)
      .padding(.horizontal, IntradaSpacing.card)
      .frame(minHeight: 44)
      .background(highlighted ? marker : IntradaColor.cardFill, in: Capsule())
      .overlay(Capsule().stroke(highlighted ? .clear : IntradaColor.hairline, lineWidth: 1))
    }
  }

  private struct PlayerKeyChip: View {
    @HotReload private var hotReload
    let key: String
    let namesKey: Bool
    let highlighted: Bool

    var body: some View {
      PlayerChip(highlighted: highlighted) {
        HStack(alignment: .firstTextBaseline, spacing: IntradaSpacing.controlGap) {
          if namesKey { Text("Key").font(IntradaFont.segment) }
          KeyText.text(key, .title)
        }
      }
    }
  }

  /// KeyRing and TimerRing as one, digits on the ring's middle at every size.
  struct PlayerRingSketch: View {
    @HotReload private var hotReload
    let size: PlayerClockSize
    var fills: [Double] = []
    var current = 0
    let elapsed: Int
    let planned: Int?
    var countLabel: String?
    var overLabel: String?

    private static let line: CGFloat = 10

    var body: some View {
      ZStack {
        arcs.padding(Self.line / 2)
        centre
      }
      .frame(width: size.ring, height: size.ring)
    }

    private var parts: [Double] {
      if KeyRingLayout.ringParts(keyCount: fills.count) > 1 { return fills }
      if fills.indices.contains(current) { return [fills[current]] }
      guard let planned, planned > 0 else { return [0] }
      return [min(Double(elapsed) / Double(planned), 1)]
    }

    private var arcs: some View {
      let count = Double(parts.count)
      let gap =
        parts.count == 1
        ? 0 : (Self.line / 2 + KeyRing.capGap) / (.pi * (size.ring - Self.line))
      let style = StrokeStyle(lineWidth: Self.line, lineCap: .round)
      return ForEach(Array(parts.enumerated()), id: \.offset) { index, used in
        let start = Double(index) / count + gap
        let end = Double(index + 1) / count - gap
        Circle().trim(from: start, to: end).stroke(IntradaColor.track, style: style)
        if used > 0 {
          Circle().trim(from: start, to: start + (end - start) * used)
            .stroke(IntradaColor.ink, style: style)
        }
      }
      .rotationEffect(.degrees(-90))
    }

    private var slot: CGFloat {
      KeyRingLayout.slotOffset(
        timerDigits: KeyRingLayout.digitHeight(
          font: IntradaFont.Hanken.semibold, size: size.digits),
        lineDigits: KeyRingLayout.digitHeight(
          font: IntradaFont.Hanken.regular, size: KeyRingLayout.lineSize),
        gap: size.lineGap)
    }

    private var centre: some View {
      ZStack {
        Text(SessionClock.clockDisplay(elapsed))
          .font(IntradaFont.timer(size.digits))
          .monospacedDigit()
          .foregroundStyle(IntradaColor.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          .digitsOnMiddle(IntradaFont.Hanken.semibold, size.digits)
          .frame(width: size.ring - 2 * Self.line - IntradaSpacing.card)
        if let countLabel { small(countLabel).offset(y: -slot) }
        if let planned {
          small("of \(SessionClock.clockDisplay(planned))").offset(y: slot)
        }
        if let overLabel { small(overLabel).offset(y: slot + 18) }
      }
      .dynamicTypeSize(.large)
    }

    private func small(_ text: String) -> some View {
      Text(text)
        .font(IntradaFont.secondary)
        .monospacedDigit()
        .foregroundStyle(IntradaColor.inkSecondary)
        .lineLimit(1)
        .digitsOnMiddle(IntradaFont.Hanken.regular, KeyRingLayout.lineSize)
    }
  }

  extension View {
    fileprivate func digitsOnMiddle(_ font: String, _ size: CGFloat) -> some View {
      alignmentGuide(VerticalAlignment.center) {
        $0[.firstTextBaseline] - KeyRingLayout.digitMid(font: font, size: size)
      }
    }
  }

  /// What the folded line opens.
  struct PlayerNotesSketchSheet: View {
    @HotReload private var hotReload
    let active: ActiveSessionView

    var body: some View {
      BottomSheet(title: "Aim and notes") {
        ScrollView {
          VStack(alignment: .leading, spacing: IntradaSpacing.section) {
            Text(active.currentItemTitle).font(IntradaFont.title)
            if let piece = active.currentRelatedPieceTitle { part("Related piece", piece) }
            if let aim = active.currentItemIntention { part("Aim", aim) }
            if let notes = active.currentItemNotes { part("Notes", notes) }
          }
          .foregroundStyle(IntradaColor.ink)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(IntradaSpacing.card)
        }
      }
    }

    private func part(_ label: String, _ text: String) -> some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
        FieldLabel(label)
        Text(text).font(IntradaFont.body)
      }
    }
  }

  // ── States ──

  extension ActiveSessionView {
    /// Everything the player can show at once. Several timed keys never show the time over line.
    static var sketchFullest: ActiveSessionView {
      var active = previewActiveKeysVariations
      active.currentItemTitle = "Enclosures through ii V i in descending thirds"
      active.currentRelatedPieceTitle = "Autumn Leaves"
      active.currentItemNotes =
        "Keep the left hand light. Land the third on the beat, breathe before the turn, "
        + "and leave the pedal out until the last four bars."
      active.currentKeyLabel = "B\u{266d} minor"
      active.record.awayOffer = previewActiveAway.record.awayOffer
      active.currentItemStartedAt = SessionClock.nowRFC3339(
        previewReferenceDate.addingTimeInterval(-740))
      active.endsAt = SessionClock.nowRFC3339(previewReferenceDate.addingTimeInterval(580))
      return active
    }
  }

  extension ActiveSessionView {
    static var sketchAimAndNotes: ActiveSessionView {
      var active = previewActiveKeyShares
      active.currentItemIntention = sketchFullest.currentItemIntention
      active.currentItemNotes = sketchFullest.currentItemNotes
      return active
    }

    static var sketchAwayAnswered: ActiveSessionView {
      var active = sketchFullest
      active.record.awayOffer = nil
      return active
    }
  }

  extension PlayerClockSketch {
    static func severalKeys(_ layout: PlayerClockLayout) -> some View {
      PlayerClockSketch(layout: layout, active: .previewActiveKeyShares)
    }
    static func timeUp(_ layout: PlayerClockLayout) -> some View {
      PlayerClockSketch(layout: layout, active: .previewActiveKeyShareUsed)
    }
    static func aimAndNotes(_ layout: PlayerClockLayout) -> some View {
      PlayerClockSketch(layout: layout, active: .sketchAimAndNotes)
    }
    static func awayAnswered(_ layout: PlayerClockLayout) -> some View {
      PlayerClockSketch(layout: layout, active: .sketchAwayAnswered)
    }
    static func fullest(_ layout: PlayerClockLayout) -> some View {
      PlayerClockSketch(layout: layout, active: .sketchFullest)
    }
  }

  #Preview("Notes fold, several keys") { PlayerClockSketch.severalKeys(.notesFold) }
  #Preview("Notes fold, time is up") { PlayerClockSketch.timeUp(.notesFold) }
  #Preview("Notes fold, aim and notes") { PlayerClockSketch.aimAndNotes(.notesFold) }
  #Preview("Notes fold, fullest") { PlayerClockSketch.fullest(.notesFold) }
  #Preview("Notes fold, sheet") { PlayerNotesSketchSheet(active: .sketchFullest) }

  #Preview("One row, several keys") { PlayerClockSketch.severalKeys(.oneRowOfButtons) }
  #Preview("One row, time is up") { PlayerClockSketch.timeUp(.oneRowOfButtons) }
  #Preview("One row, aim and notes") { PlayerClockSketch.aimAndNotes(.oneRowOfButtons) }
  #Preview("One row, fullest") { PlayerClockSketch.fullest(.oneRowOfButtons) }

  #Preview("Words scroll, several keys") { PlayerClockSketch.severalKeys(.wordsScroll) }
  #Preview("Words scroll, time is up") { PlayerClockSketch.timeUp(.wordsScroll) }
  #Preview("Words scroll, aim and notes") { PlayerClockSketch.aimAndNotes(.wordsScroll) }
  #Preview("Words scroll, fullest") { PlayerClockSketch.fullest(.wordsScroll) }
#endif
