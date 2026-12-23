import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class ComponentSnapshotTests: SnapshotTestCase {
  func testScoreRing() {
    let rings = ZStack {
      PaperBackground()
      HStack(spacing: 18) {
        ScoreRing(score: nil)
        ForEach([1, 4, 7, 10], id: \.self) { ScoreRing(score: $0) }
      }
      .padding(16)
    }
    assertFitted(rings)
  }

  func testScoreRingHero() {
    let hero = ZStack {
      PaperBackground()
      HStack(spacing: 24) {
        ScoreRing(score: 7, size: 132, showsScale: true)
        ScoreRing(score: nil, size: 132, showsScale: true)
      }
      .padding(16)
    }
    assertFitted(hero)
  }

  func testScoreRingFollowsTheCoreLimits() {
    let limits = LimitsView(
      metreBeatsMin: 1, metreBeatsMax: 12, metreUnits: [4],
      plannedDurationMinSecs: 60, plannedDurationMaxSecs: 3600, plannedDurationDefaultSecs: 300,
      sessionLengthMinMins: 5, sessionLengthMaxMins: 120, sessionLengthStepMins: 5,
      sessionLengthDefaultMins: 30,
      scoreMin: 1, scoreMax: 5,
      clickTempoStep: 2, clickTempoDefault: 96,
      clickTempoBands: [TempoBand(unit: 4, min: 40, max: 208)],
      clickMetrePresets: LimitsView.preview.clickMetrePresets,
      clickBars: LimitsView.preview.clickBars,
      plannedDurationMinMins: 1, plannedDurationMaxMins: 60, plannedDurationDefaultMins: 5,
      itemMinutesDefaultMins: 10, playNoteMaxChars: 500)
    let rings = ZStack {
      PaperBackground()
      HStack(spacing: 24) {
        ScoreRing(score: 4, size: 132, showsScale: true)
        ScoreRing(score: 9, size: 132, showsScale: true)
      }
      .environment(\.scoreRange, limits.scoreRange)
      .padding(16)
    }
    assertFitted(rings)
  }

  func testScoreRingKeyLabels() {
    let rings = ZStack {
      PaperBackground()
      HStack(spacing: 18) {
        ScoreRing(score: nil, size: 44, labelOverride: "C")
        ScoreRing(score: 6, size: 44, labelOverride: "G")
        ScoreRing(score: 9, size: 44, labelOverride: "B\u{266D}")
      }
      .padding(16)
    }
    assertFitted(rings)
  }

  func testTagChip() {
    let chips = ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 8) {
          TagChip("Baroque")
          TagChip("Sight-reading", onRemove: {})
          TagChip("+2")
        }
        .padding(IntradaSpacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        HStack(spacing: 8) {
          TagChip("Exam piece", style: .outlined)
          TagChip("Left hand", style: .outlined, onRemove: {})
        }
      }
      .padding(16)
    }
    assertFitted(chips)
  }

  func testBottomSheet() {
    assertSnapshot(of: host(bottomSheet), as: config)
  }

  private var bottomSheet: some View {
    BottomSheet(
      title: "Keys",
      leadingAction: { Button("Cancel") {} },
      content: {
        Text("C major, G major, D major")
          .font(IntradaFont.body)
          .foregroundStyle(IntradaColor.ink)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(IntradaSpacing.card)
          .cardSurface()
          .padding(IntradaSpacing.card)
        Spacer()
      }
    )
  }

  func testFormErrorBanner() {
    let banners = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.controlGap) {
        FormErrorBanner(message: "Title must be between 1 and 500 characters")
        FormErrorBanner(message: "Composer must be between 1 and 200 characters")
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(banners)
  }

  func testPlaceholderContent() {
    let placeholder = ZStack {
      PaperBackground()
      PlaceholderContent(
        systemImage: "books.vertical",
        message: "Pieces and exercises will live here.",
        actions: [
          .init(title: "Add piece or exercise", identifier: "library.empty.add") {}
        ])
    }
    assertSnapshot(of: host(placeholder), as: config)
  }

  func testScreenScaffold() {
    let screen = NavigationStack {
      ScreenScaffold(
        title: "Library", subtitle: "8 pieces · 4 exercises",
        trailing: .init(label: "Add item", action: {})
      ) {
        Text("Clair de Lune")
          .font(IntradaFont.cardTitle)
          .foregroundStyle(IntradaColor.ink)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(IntradaSpacing.card)
          .cardSurface()
          .padding(IntradaSpacing.card)
          .frame(maxHeight: .infinity, alignment: .top)
      }
    }
    assertSnapshot(of: host(screen), as: config)
  }

  func testSectionHeader() {
    assertFitted(sectionHeaders)
  }

  private var sectionHeaders: some View {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        SectionHeader(title: "Recently practised")
        SectionHeader(title: "Used in", caption: "3 pieces")
        SectionHeader(title: "Last five weeks", trailing: "best week · 95m")
        SectionHeader(title: "Chord chart", action: .init(title: "Edit", perform: {}))
      }
      .padding(IntradaSpacing.card)
    }
  }

  func testHairlineDivider() {
    let dividers = ZStack {
      PaperBackground()
      VStack(spacing: 0) {
        Color.clear.frame(height: 40)
        HairlineDivider()
        HStack(spacing: 0) {
          Color.clear.frame(width: 80)
          HairlineDivider(axis: .vertical)
          Color.clear.frame(width: 80)
          HairlineDivider(axis: .vertical, colour: IntradaColor.divider)
          Spacer()
        }
        .frame(height: 40)
      }
      .cardSurface()
      .padding(IntradaSpacing.section)
    }
    assertFitted(dividers)
  }

  func testCard() {
    let cards = ZStack {
      PaperBackground()
      VStack(spacing: 24) {
        Color.clear.frame(height: 64).cardSurface()
        Color.clear.frame(height: 64).cardSurface().cardShadow()
      }
      .padding(24)
    }
    assertFitted(cards)
  }

  func testSegmentedPills() {
    let pills = ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: 24) {
        SegmentedPills(
          options: [ItemKind.piece, .exercise], selection: .constant(.exercise), label: \.label,
          font: IntradaFont.segment, layout: .fullWidthTrack)
        SegmentedPills(
          options: ["2 + 2 + 3", "2 + 3 + 2", "3 + 2 + 2"], selection: .constant("2 + 3 + 2"),
          label: { $0 }, layout: .wrappingTrack)
      }
      .padding(16)
    }
    assertFitted(pills)
  }

  func testSegmentedProgress() {
    let strips = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        SegmentedProgress(types: [.piece, .exercise, .exercise, .piece, .piece], filled: 2)
        SegmentedProgress(types: [.piece, .exercise, .piece], filled: 2, parts: [1, 0.4, 0])
        SegmentedProgress(count: 12, filled: 7, label: "7 of 12 solid")
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(strips)
  }

  func testKeyRing() {
    let rings = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        HStack(spacing: IntradaSpacing.section) {
          KeyRing(
            fills: [0.35, 0, 0], current: 0, keyName: "C major", countLabel: "Key 1 of 3",
            elapsed: 70, planned: 200)
          KeyRing(
            fills: [1, 1, 1, 1, 0.5, 0, 0, 0, 0, 0, 0, 0, 0], current: 4, keyName: "E major",
            countLabel: "Key 5 of 13", elapsed: 30, planned: 60)
        }
        HStack(spacing: IntradaSpacing.section) {
          KeyRing(elapsed: 252, planned: 480)
          KeyRing(elapsed: 252, planned: nil)
        }
        HStack(spacing: IntradaSpacing.section) {
          KeyRing(size: .medium, elapsed: 740, planned: 480, overMinutes: 4)
          KeyRing(size: .small, elapsed: 740, planned: 480, overMinutes: 4)
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(rings, width: 520)
  }

  // Past an hour on the smallest phone, where the time comes closest to the arcs.
  func testKeyRingLargeText() {
    let ring = ZStack {
      PaperBackground()
      KeyRing(
        size: .small, fills: [1, 1, 0], current: 1, keyName: "B\u{266d} harmonic minor",
        countLabel: "Key 10 of 12",
        elapsed: 3_661, planned: 3_600
      )
      .padding(IntradaSpacing.section)
    }
    .dynamicTypeSize(.xxxLarge)
    assertFitted(ring, width: 260)
  }

  func testPlayerKeyControl() {
    let controls = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        PlayerKeyControl(key: "C major", highlighted: true) {}
        PlayerKeyControl(key: "B\u{266d} major", highlighted: true) {}.marker(.sky)
        PlayerKeyControl(key: "C major", highlighted: false) {}
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(controls)
  }

  func testMoveOnCard() {
    let cards = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        MoveOnCard(caption: "Next key", name: "G major") {}
        MoveOnCard(caption: "Time for the next key", name: "G major", timeUp: true) {}
        MoveOnCard(caption: "Time for the next item", name: "Hanon No. 1", timeUp: true) {}
          .marker(.sky)
        MoveOnCard(caption: "Finish session") {}
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(cards)
  }

  func testSectionTitle() {
    let titles = ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        SectionTitle("Recent sessions")
        HeroPanel {
          SectionTitle("Then", tint: IntradaColor.onAccent.opacity(IntradaOpacity.secondary))
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(titles)
  }

  func testFieldCard() {
    let cards = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.cardCompact) {
        FieldCard("Beats in the bar") {
          Text("4").font(IntradaFont.body).foregroundStyle(IntradaColor.ink)
        }
        FieldCard("Beat value") {
          SegmentedPills(
            options: [2, 4, 8], selection: .constant(4), label: { "\($0)" },
            layout: .fullWidthTrack)
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(cards)
  }

  func testFieldLabel() {
    let labels = ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        FieldLabel("Key")
        FieldLabel("Title", tint: IntradaColor.danger)
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(labels)
  }

  func testSwitchRow() {
    let rows = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.cardCompact) {
        SwitchRow(title: "Include in warm-up?", isOn: .constant(true), identifier: "on")
          .padding(IntradaSpacing.card)
          .cardSurface()
        SwitchRow(
          title: "Include in warm-up?", isOn: .constant(true), identifier: "glyph",
          leadingSymbol: WarmUpGlyph.symbol
        )
        .padding(IntradaSpacing.card)
        .cardSurface()
        SwitchRow(title: "Planned duration", isOn: .constant(false), identifier: "off")
          .padding(IntradaSpacing.card)
          .cardSurface()
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(rows)
  }

  func testFormField() {
    let fields = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.cardCompact) {
        VStack(spacing: 0) {
          FormField(label: "Title", text: .constant("Clair de Lune"), placeholder: "Required")
          HairlineDivider()
          FormField(label: "Tempo marking", text: .constant(""), placeholder: "e.g. Allegro")
          HairlineDivider()
          FormField(
            label: "Bars", text: .constant(""), placeholder: "1 to 16",
            note: "Optional. Bar 12, or 12 to 14")
        }
        .cardSurface()
        FormField(label: "Title", text: .constant(""), placeholder: "Required", faulted: true)
          .cardSurface()
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(fields)
  }

  func testProfileBadge() {
    let badges = ZStack {
      PaperBackground()
      HStack(spacing: IntradaSpacing.card) {
        ProfileBadge(icon: .cello, size: 44)
        ProfileBadge(icon: .cello).marker(.mint)
        ProfileBadge(icon: .other, size: IntradaGlyph.hero).marker(.lavender)
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(badges)
  }

  func testPrimaryButtons() {
    let buttons = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        MarkerButton("Save session") {}
        BrandBarButton(action: {}) {
          Image(systemName: "play.fill")
          Text("Start session · 10 min")
        }
      }
      .padding(16)
    }
    assertFitted(buttons)
  }

  func testAddRowButtonVariants() {
    let buttons = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        AddRowButton(title: "Add a related exercise") {}
        AddRowButton(title: "Add a related exercise", style: .plain) {}
      }
      .padding(16)
    }
    assertFitted(buttons)
  }

  // The preview week the screens read ends on today, so this one is read mid-week (#2144).
  func testWeekStripDimsDaysStillToCome() {
    let week = PracticeWeekView.previewMidWeek
    let strip = ZStack {
      PaperBackground()
      WeekStrip(days: week.days, selected: .constant(week.days[Int(week.openingDay)].date))
        .padding(IntradaSpacing.card)
    }
    assertFitted(strip)
  }

  func testScoreSelector() {
    let selectors = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        ForEach([0, 4, 10], id: \.self) { score in
          ScoreSelector(
            score: score, range: 1...10, accessibilityLabel: "Confidence for Clair de Lune"
          ) { _ in }
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(selectors)
  }

  func testScoreStepper() {
    let states: [(Int, ScoreStepper.Origin)] = [
      (4, .lastTime), (5, .today), (6, .suggested), (10, .today), (1, .notScored),
    ]
    let steppers = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        ForEach(Array(states.enumerated()), id: \.offset) { _, state in
          ScoreStepper(
            score: state.0, origin: state.1, range: LimitsView.preview.scoreRange,
            accessibilityLabel: "Score for D major"
          ) { _ in }
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(steppers)
  }

  func testScoreStepperLargestText() {
    let states: [(Int, ScoreStepper.Origin)] = [
      (4, .lastTime), (6, .suggested), (1, .notScored), (5, .today),
    ]
    let steppers = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        ForEach(Array(states.enumerated()), id: \.offset) { _, state in
          ScoreStepper(
            score: state.0, origin: state.1, range: LimitsView.preview.scoreRange,
            accessibilityLabel: "Score for D major"
          ) { _ in }
        }
      }
      .padding(IntradaSpacing.section)
    }
    .dynamicTypeSize(.xxxLarge)
    assertFitted(steppers)
  }

  func testScoreStepperSessionLength() {
    let steppers = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        ForEach([20, 5], id: \.self) { minutes in
          ScoreStepper(
            score: minutes, caption: .unit("minutes"), range: 5...120, step: 5,
            figure: IntradaFont.timer(32), typing: true,
            accessibilityLabel: "Session length", accessibilityValue: "\(minutes) minutes"
          ) { _ in }
        }
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(steppers)
  }

  func testOutlineButton() {
    let buttons = ZStack {
      PaperBackground()
      HStack(spacing: IntradaSpacing.controlGap) {
        OutlineButton(title: "Fill with suggestions") {}
        OutlineButton(title: "Stretch to fit") {}
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(buttons)
  }

  func testMinutesUsedMeter() {
    let meters = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        MinutesUsedMeter(
          summary: "72 of 60 min", stateLine: "12 min over", usedMins: 72, lengthMins: 60,
          state: .over)
        MinutesUsedMeter(
          summary: "15 of 60 min, plus 2 untimed", stateLine: "45 min left", usedMins: 15,
          lengthMins: 60, state: .under)
        MinutesUsedMeter(
          summary: "60 of 60 min", stateLine: "Fits exactly", usedMins: 60, lengthMins: 60,
          state: .exact)
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(meters)
  }

  func testTempoDrag() {
    let limits = LimitsView.preview
    let band = limits.clickBand(unit: 4)
    let steppers = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        TempoDrag(value: .constant(88), step: limits.clickStep, band: band)
        TempoDrag(
          value: .constant(168), unit: 8, step: limits.clickStep,
          band: limits.clickBand(unit: 8))
        TempoDrag(value: .constant(band.upperBound), step: limits.clickStep, band: band)
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(steppers)
  }

  func testLibraryItemCard() {
    var priority = LibraryItemView.previewPiece
    priority.priority = true
    priority.tags = ["recital", "memorised"]
    var warmUp = LibraryItemView.previewPiece
    warmUp.id = "warm-up"
    warmUp.includeInWarmUp = true
    warmUp.priority = true
    warmUp.tags = ["warm-up"]
    var majorScales = LibraryItemView.previewExercise
    majorScales.id = "scales-twelve"
    majorScales.title = "Major scales"
    majorScales.subtitle = ""
    majorScales.keys = KeyHelper.circle(.major).map { key in
      ItemKeyView(
        key: key, label: KeyHelper.display(key) ?? "", latestScore: nil, caption: "Not played")
    }
    var arpeggios = LibraryItemView.previewScales
    arpeggios.id = "arpeggios"
    arpeggios.title = "Arpeggios"
    let rows = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.cardCompact) {
        LibraryItemCard(item: priority, showsMastery: true, showsMissingDetailsPrompt: true)
        LibraryItemCard(item: warmUp, showsMastery: true, showsMissingDetailsPrompt: true)
        LibraryItemCard(item: majorScales, showsMastery: true, showsMissingDetailsPrompt: true)
        LibraryItemCard(
          item: .previewExerciseWithTwelveVariations, showsMastery: true,
          showsMissingDetailsPrompt: true)
        LibraryItemCard(item: .previewScales, showsMastery: true, showsMissingDetailsPrompt: true)
        SelectableLibraryRow(
          item: .previewExercise, added: true, addHint: "Adds it to the session",
          removeHint: "Removes it from the session", action: {})
        SelectableLibraryRow(
          item: arpeggios, added: false, addHint: "Adds it to the session",
          removeHint: "Removes it from the session", action: {})
      }
      .padding(IntradaSpacing.card)
    }
    assertFitted(rows)
  }

  /// The one tick, chosen and not, with a caption under the label (#3201).
  func testTickRow() {
    let rows = VStack(spacing: 0) {
      TickRow(label: "jazz", chosen: true, identifier: "tick.chosen", toggle: {})
      HairlineDivider().padding(.leading, IntradaSpacing.card)
      TickRow(
        label: "G major", caption: "Scored 3, 2 weeks ago", chosen: false,
        identifier: "tick.empty", toggle: {})
    }
    .cardSurface()
    .padding(IntradaSpacing.card)
    .background(IntradaColor.paperTop)
    assertFitted(rows)
  }

  func testMasteryDeltaToast() {
    let toasts = ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        MasteryDeltaToast(title: "Clair de Lune moved up", subtitle: nil, was: 3, now: 4)
        MasteryDeltaToast(title: "Mastery up", subtitle: "Clair de Lune", was: 5, now: 7)
      }
      .padding(IntradaSpacing.section)
    }
    assertFitted(toasts)
  }
}

/// The dark hero surface a tinted section title sits on.
private struct HeroPanel<Content: View>: View {
  @Environment(\.heroGradient) private var heroGradient
  @ViewBuilder let content: Content

  var body: some View {
    content
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(IntradaSpacing.card)
      .background(heroGradient)
      .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
  }
}
