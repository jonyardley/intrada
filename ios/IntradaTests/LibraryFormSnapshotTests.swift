import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class LibraryFormSnapshotTests: SnapshotTestCase {
  func testLibraryAddScreenWithError() {
    assertSnapshot(
      of: host(LibraryAddScreen(previewError: "A piece needs a composer.")), as: config)
  }

  func testLibraryEditScreenWithError() {
    assertSnapshot(
      of: host(LibraryEditScreen(item: .previewDetail, previewError: "A piece needs a composer.")),
      as: config)
  }

  func testLibraryAddScreen() {
    assertSnapshot(of: host(LibraryAddScreen()), as: config)
  }

  func testLibraryAddScreenExercise() {
    assertSnapshot(of: host(LibraryAddScreen(defaultKind: .exercise)), as: config)
  }

  /// #1783, #1831: rows in place of Key, which the core hides once a row exists,
  /// and a refused rung marking the section while the banner names it.
  func testLibraryAddScreenMarksTheVariations() {
    let form = ItemFormModel(kind: .exercise)
    form.title = "Arpeggios"
    form.variations = ["C", "F", "c"].map { VariationRow(label: $0) }
    form.formError = "Duplicate variation \u{201c}c\u{201d}"
    form.mark(.piece(field: .variations))
    assertSnapshot(
      of: host(LibraryAddScreen(previewForm: form).environment(\.showsVariations, true)),
      as: config)
  }

  func testLibraryAddScreenStaged() {
    let form = ItemFormModel(kind: .piece)
    form.title = "Alice in Wonderland"
    form.composer = "Sammy Fain"
    form.chartText = "[A]\n| Dm7 | G7 | Cmaj7 | A7alt |\n| Dm7 | G7 | Cmaj7 | Cmaj7 |"
    form.stagedExercises = [
      .draft(
        id: UUID(), title: "Guide tones, ii to V to I",
        key: Key(letter: .c, accidental: .natural, mode: .major), bpm: "80"),
      .existing(id: "ex-1", title: "Shell voicings", meta: "C major"),
    ]
    assertSnapshot(of: host(LibraryAddScreen(previewForm: form)), as: config)
  }

  /// #1595: the banner says what, the field says where. The wash and the
  /// recoloured label are the whole treatment, so a pixel diff is what holds
  /// them.
  func testLibraryAddScreenMarksTheFieldAtFault() {
    let form = ItemFormModel(kind: .piece)
    form.title = "Alice in Wonderland"
    form.formError = "Composer must be between 1 and 200 characters"
    form.mark(.piece(field: .composer))
    assertSnapshot(of: host(LibraryAddScreen(previewForm: form)), as: config)
  }

  /// #1595: the whole form with a chart staged and two rows, the second one
  /// marked. This is what holds the wiring from the target the core sent to the
  /// row and section that carry it, which the component snapshots cannot see.
  func testLibraryAddScreenMarksTheStagedRowInContext() {
    let form = ItemFormModel(kind: .piece)
    form.title = "Alice in Wonderland"
    form.composer = "Sammy Fain"
    form.chartText = "| Dm7 | G7 | Cmaj7 | A7alt |"
    form.stagedExercises = [
      .existing(id: "ex-1", title: "Shell voicings", meta: "C major"),
      .draft(
        id: UUID(), title: "Untitled", key: Key(letter: .c, accidental: .natural, mode: .major),
        bpm: "80"),
    ]
    form.formError = "Title must be between 1 and 500 characters"
    form.mark(.exercise(index: 1, field: .title))
    assertSnapshot(of: host(LibraryAddScreen(previewForm: form)), as: tallFormConfig)
  }

  /// #1595: the row the refused save named wears the wash and a danger bar in
  /// place of its kind bar, and only that row does.
  func testDraftItemRowAtFault() {
    let rows = VStack(spacing: 0) {
      DraftItemRow(title: "Shell voicings", meta: "C major", onRemove: {})
      HairlineDivider()
      DraftItemRow(
        title: "Untitled", meta: nil, faulted: true, faultedField: .title, onRemove: {})
    }
    .background(IntradaColor.cardFill)
    .padding(IntradaSpacing.card)
    .frame(width: 390)
    .background(PaperBackground())

    assertSnapshot(of: rows, as: .image(layout: .sizeThatFits))
  }

  /// #1595: a refused bar puts a danger edge on the chart block, the one thing
  /// that changes on a chart the shell cannot parse.
  func testStagedChartCardAtFault() {
    let card = VStack(spacing: IntradaSpacing.card) {
      StagedChartCard(
        text: "| Dm7 | G7 | Hxyz | Cmaj7 |", faulted: true,
        faultedBarNumber: 3, onEdit: {}
      )
      .cardSurface()
      StagedChartCard(
        text: "| Dm7 | G7 | Cmaj7 | A7alt |", onEdit: {}
      )
      .cardSurface()
    }
    .padding(IntradaSpacing.card)
    .frame(width: 390)
    .background(PaperBackground())

    assertSnapshot(of: card, as: .image(layout: .sizeThatFits))
  }

  func testDraftItemRows() {
    let rows = VStack(spacing: 0) {
      DraftItemRow(title: "Guide tones, ii to V to I", meta: "C major · 80 bpm", onRemove: {})
      HairlineDivider()
      DraftItemRow(title: "Shell voicings", meta: "C major", onRemove: {})
      HairlineDivider()
      DraftItemRow(title: "No key or tempo yet", meta: nil, onRemove: {})
    }
    .background(IntradaColor.cardFill)
    .padding(IntradaSpacing.card)
    .frame(width: 390)
    .background(PaperBackground())

    assertSnapshot(of: rows, as: .image(layout: .sizeThatFits))
  }

  func testLibraryEditScreen() {
    assertSnapshot(of: host(LibraryEditScreen(item: .previewDetail)), as: config)
  }

  func testLibraryEditScreenExercise() {
    assertSnapshot(of: host(LibraryEditScreen(item: .previewExercise)), as: config)
  }

  /// #1783, #2246: the saved rows, read-only, ready to reorder and remove.
  func testLibraryEditScreenExerciseWithVariations() {
    assertSnapshot(
      of: host(
        LibraryEditScreen(item: .previewExerciseWithVariations)
          .environment(\.showsVariations, true)),
      as: config)
  }

  func testKeyPickerCollapsed() {
    let pickers = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        VStack(spacing: 0) {
          KeyPicker(label: "Key", key: .constant(nil))
        }.cardSurface()
        VStack(spacing: 0) {
          KeyPicker(label: "Key", key: .constant(Key(letter: .g, accidental: .flat, mode: .major)))
        }.cardSurface()
      }
      .padding(16)
    }
    assertSnapshot(of: host(pickers), as: config)
  }

  func testKeyPickerExpandedEmpty() {
    let picker = ZStack {
      PaperBackground()
      VStack(spacing: 0) {
        KeyPicker(
          label: "Key", key: .constant(nil), initiallyExpanded: true)
      }
      .cardSurface()
      .padding(16)
    }
    assertSnapshot(of: host(picker), as: config)
  }

  func testKeyPickerExpandedEnharmonic() {
    let picker = ZStack {
      PaperBackground()
      VStack(spacing: 0) {
        KeyPicker(
          label: "Key", key: .constant(Key(letter: .g, accidental: .flat, mode: .major)),
          initiallyExpanded: true)
      }
      .cardSurface()
      .padding(16)
    }
    assertSnapshot(of: host(picker), as: config)
  }

  func testAutocompleteField() {
    let pool = ["Bach", "Beethoven", "Brahms", "Chopin", "Debussy"]
    let fields = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        VStack(spacing: 0) {
          AutocompleteField(
            label: "Composer", text: .constant("B"), suggestions: pool,
            initiallyShowingSuggestions: true)
        }.cardSurface()
        VStack(spacing: 0) {
          AutocompleteField(label: "Composer", text: .constant("Ravel"), suggestions: pool)
        }.cardSurface()
      }
      .padding(16)
    }
    assertSnapshot(of: host(fields), as: config)
  }

  func testTagChipInput() {
    let pool = ["classical", "recital", "jazz", "warm-up", "technique", "etude"]
    let fields = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        VStack(spacing: 0) {
          TagChipInput(
            label: "Tags", tags: .constant(["classical", "recital"]), suggestions: pool,
            initiallyShowingSuggestions: true)
        }.cardSurface()
        VStack(spacing: 0) {
          TagChipInput(label: "Tags", tags: .constant([]), suggestions: pool)
        }.cardSurface()
      }
      .padding(16)
    }
    assertSnapshot(of: host(fields), as: config)
  }

  // #3197: a removable chip keeps its 44 point tap area and still truncates in a narrow slot.
  func testTagChipLongTagNarrow() {
    let fields = ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: 16) {
        TagChip("an-extremely-long-tag-name-that-cannot-fit-in-this-narrow-slot", onRemove: {})
          .frame(width: 160)
        TagChip("jazz", onRemove: {})
      }
      .padding(16)
    }
    assertSnapshot(of: host(fields), as: config)
  }

  func testLinkedExercisePicker() {
    // Three exercises; the first is already related (pre-selected → check), the
    // rest show the outlined add control.
    let sheet = LinkedItemPickerSheet(
      kind: .exercise,
      library: [
        .previewExercise,
        LibraryItemFixture.view(
          id: "exercise-2", itemType: .exercise, title: "Db Major Scale",
          key: Key(letter: .d, accidental: .flat, mode: .major)),
        LibraryItemFixture.view(id: "exercise-3", itemType: .exercise, title: "Arpeggios in Db"),
      ],
      linkedIds: ["exercise-1"],
      onApply: { _, _ in .accepted })
    assertSnapshot(of: host(sheet), as: config)
  }

  // #1616: the create trigger plus a drafted row, alongside the ordinary list.
  func testLinkedExercisePickerWithDraft() {
    let sheet = LinkedItemPickerSheet(
      kind: .exercise,
      library: [.previewExercise],
      linkedIds: [],
      existingDrafts: [
        .draft(
          id: UUID(), title: "Guide tones, ii to V to I",
          key: Key(letter: .c, accidental: .natural, mode: .major), bpm: "80")
      ],
      onApply: { _, _ in .accepted })
    assertSnapshot(of: host(sheet), as: config)
  }

  func testLinkedPiecePicker() {
    let sheet = LinkedItemPickerSheet(
      kind: .piece,
      // The whole library goes in; the core leaves only the pieces (#1999).
      library: [
        .previewPiece, .previewExercise, piece(id: "piece-9", "Blue Bossa", "Kenny Dorham"),
      ],
      linkedIds: [LibraryItemView.previewPiece.id],
      onApply: { _, _ in .accepted })
    assertSnapshot(of: host(sheet), as: config)
  }

  /// The four states a simulator can reach. There is no camera on one, so the
  /// live preview and the capture itself are only checkable on a device
  /// (#1460); what these pin is that the chrome over the backdrop stays legible
  /// and laid out.
  func testPageCameraStates() {
    let states = ZStack {
      IntradaColor.viewerBackdrop
      VStack(spacing: 24) {
        PageCameraShutter(disabled: false, onPress: {})
        PageCameraFailure(message: "Couldn't take the photo. Try again.")
        PageCameraBlocked(access: .denied, onOpenSettings: {})
        PageCameraUnstartable()
      }
    }
    assertSnapshot(of: host(states), as: config)
  }

  /// The confirm step, which is the fix: the page you approve is the page that
  /// gets stored, where the scanner kept one shot of several without saying so.
  func testPageCameraConfirm() {
    let confirm = ZStack {
      IntradaColor.viewerBackdrop
      CapturedPageConfirm(page: Self.page, onKeep: {}, onRetake: {})
        .padding(16)
    }
    assertSnapshot(of: host(confirm), as: config)
  }

  private func piece(id: String, _ title: String, _ composer: String) -> LibraryItemView {
    LibraryItemFixture.view(id: id, title: title, subtitle: composer)
  }
}
