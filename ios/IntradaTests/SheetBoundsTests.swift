import SharedTypes
import Testing

@testable import Intrada

/// The metronome and entry-settings sheets and the mark pills offer what the
/// core validates rather than numbers of their own (#1512, #2042), so the
/// fixture's bounds are deliberately unlike the ones shipping today.
@MainActor
struct SheetBoundsTests {
  private let limits = LimitsView(
    metreBeatsMin: 5, metreBeatsMax: 7, metreUnits: [4, 16],
    plannedDurationMinSecs: 90, plannedDurationMaxSecs: 630, plannedDurationDefaultSecs: 480,
    sessionLengthMinMins: 15, sessionLengthMaxMins: 45, sessionLengthStepMins: 15,
    sessionLengthDefaultMins: 30,
    scoreMin: 2, scoreMax: 6,
    clickTempoStep: 2, clickTempoDefault: 96,
    clickTempoBands: [TempoBand(unit: 4, min: 40, max: 208)],
    clickMetrePresets: LimitsView.preview.clickMetrePresets,
    clickBars: LimitsView.preview.clickBars,
    // Unlike the seconds on purpose: the sheet reads the core's minutes (#2467).
    plannedDurationMinMins: 3, plannedDurationMaxMins: 9, plannedDurationDefaultMins: 7,
    itemMinutesDefaultMins: 10, playNoteMaxChars: 12)

  private func clickSheet() -> ClickSheet {
    ClickSheet(click: ClickController(), bpm: 120, limits: limits)
  }

  private func entrySheet() -> EntrySettingsSheet {
    EntrySettingsSheet(entry: .previewGroupedScales, limits: limits)
  }

  @Test func theBeatsStepperOffersTheMetreRangeTheCoreAccepts() {
    #expect(clickSheet().beatsRange == 5...7)
  }

  @Test func theBeatValuePillsOfferTheUnitsTheCoreAccepts() {
    #expect(clickSheet().unitOptions == [4, 16])
  }

  @Test func theDurationStepperOffersTheCoresWholeMinutes() {
    #expect(entrySheet().durationRange == 3...9)
  }

  @Test func anEntryWithNoPlannedDurationStartsAtTheCoresDefault() {
    #expect(
      EntrySettingsSheet.initialPlannedMinutes(for: .previewGroupedScales, limits: limits) == 7)
  }

  @Test func anEntryThatAlreadyHasAPlannedDurationKeepsIt() {
    #expect(
      EntrySettingsSheet.initialPlannedMinutes(
        for: .previewGroupedScalesConfigured, limits: limits) == 6
    )
  }
}
