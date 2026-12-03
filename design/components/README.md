# Component catalogue

Every component the screens are built from, with one page each: what it is
for, how it looks and behaves, and pictures from the
snapshot tests. Agents and people read the same pages; the Claude Design
system shows a copy, published from here and never edited there (#2620).

**Before building a screen,** reach for a component below. If one almost fits,
add a parameter to it. Never ship a one-off copy: hand-rolled copies are the
first source of drift.

**Changing a component** starts with its page: change the words, then the
SwiftUI version, then record the snapshots
(`docs/design-workflow.md`). A new component starts as a new page from
[`_template.md`](_template.md) and a row here. A new control's page and its
chosen look come before any screen uses it ("A new control" in
`docs/design-workflow.md`).

`scripts/check-components.sh` runs in `just check` and fails when a row has no
page, a page has no row, or a page names a file, symbol or snapshot that does
not exist. Rows without a link are still to be written.

| Component | What it is for |
|---|---|
| [Card](Card/README.md) | The white surface every grouped block of content sits on |
| [SegmentedPills](SegmentedPills/README.md) | Choosing one of two to five options in place |
| [MarkerButton](MarkerButton/README.md) | The one call to action on a screen, in the musician's highlighter |
| [TagChip](TagChip/README.md) | A tag on an item, removable when editing |
| [TypeBadge](TypeBadge/README.md) | Piece or exercise, at a glance |
| [ScoreRing](ScoreRing/README.md) | A score from 1 to 10, or none yet |
| [BottomSheet](BottomSheet/README.md) | A short task over the current screen |
| [GlobalBanner](GlobalBanner/README.md) | An error or notice for the whole app |
| [FormErrorBanner](FormErrorBanner/README.md) | Why a form could not be saved |
| [PlaceholderContent](PlaceholderContent/README.md) | An empty screen or list, with what to do next |
| [ScreenScaffold](ScreenScaffold/README.md) | Every top-level screen's chrome, safe areas and background |
| [SectionHeader](SectionHeader/README.md) | A section's title with an optional action |
| [HairlineDivider](HairlineDivider/README.md) | The 1 point line between rows |
| [SegmentedProgress](SegmentedProgress/README.md) | Progress through a session's items |
| [SectionTitle](SectionTitle/README.md) | The secondary-ink label above a section |
| [FieldCard](FieldCard/README.md) | A form field with its label inside the card |
| [FieldLabel](FieldLabel/README.md) | A field's label, in secondary ink |
| [SwitchRow](SwitchRow/README.md) | A setting turned on or off, inside a card |
| [TabBar](TabBar/README.md) | The four tabs along the bottom of the app |
| [ScoreSelector](ScoreSelector/README.md) | Giving an item, a play or a session its mark |
| [ScoreStepper](ScoreStepper/README.md) | Nudging a key's score from last time, or the session length, with minus and plus |
| [DragValue](DragValue/README.md) | Setting a tempo or other number by dragging it up or down |
| [ReflectionKeySheet](ReflectionKeySheet/README.md) | One key's tempo and note after an item, opened from its name |
| [LibraryItemCard](LibraryItemCard/README.md) | A piece or exercise in a list, with its mark |
| [MasteryDeltaToast](MasteryDeltaToast/README.md) | The celebration banner for the biggest rise in a mark |
| [SessionCard](SessionCard/README.md) | One past practice session, with its time, items and what was played |
| [WeekStrip](WeekStrip/README.md) | Picking a day of the week on the Practice home |
| [RecentSessions](RecentSessions/README.md) | An item's marks from its last few sessions, with the trend |
| [MasteryDial](MasteryDial/README.md) | The average mark across the library, as a ring |
| [AddRowButton](AddRowButton/README.md) | The full-width row that adds something to a list |
| [ConsistencyBars](ConsistencyBars/README.md) | Minutes practised each week, as bars |
| [FormField](FormField/README.md) | A labelled text field in a form |
| [ProfileBadge](ProfileBadge/README.md) | The musician's instrument, the way into their profile |
| [OutlineButton](OutlineButton/README.md) | A small outlined offer under the content it changes |
| [MinutesUsedMeter](MinutesUsedMeter/README.md) | Minutes used against the session length, in words and as a bar |
| [MoveOnLine](MoveOnLine/README.md) | A quiet line under the player's big button that moves on, naming where it goes |
| [MoveOnCard](MoveOnCard/README.md) | A card under the player's pause button that moves on, naming where it goes (proposed) |
