Owner: Jon. Last checked against the code on 1 Jan 2027.

Intrada is a practice notebook for musicians, with an iPhone app. This is the written look of the app, beside the component catalogue in `design/components/` (T37 in [the design principles](design-principles.md)). A design option and its review read it; `Theme.swift` and the catalogue pages stay the source.

## Paper, ink and one highlighter

- Set every page on the paper fade, `paperFadeTop` at the top of the screen to `paperFadeBottom` at the foot (PaperBackground). It is pinned to the screen: content scrolls over it, and no bar paints a band across it. A sheet is flat `paperTop`.
- Measure contrast against `paperFadeBottom`, the darkest paper: `inkSecondary` text is 4.60:1 there and `inkFaintIcon` marks 3.28:1.
- Set text and anything you can press in `ink`. Interactive colour on paper is ink; there is no brand hue (`accent` is `ink`).
- Set secondary lines and every label in `inkSecondary`.
- The only bright colour is the musician's highlighter: one of eight pastels they choose (`marker-butter` to `marker-powder`), `marker` (butter) by default. Use it only as a fill with `ink` on it (12.3:1 on butter): the one primary button on a screen (MarkerButton), the swipe under page titles, the chip that says "Piece" on an item's page (TypeBadge), the key being played (PlayerKeyControl) until its time is up and then the card that moves on (MoveOnCard), the celebration glyph and the sounding beats in the metronome settings. Never set text or an outline in it; butter on paper is about 1.1:1.
- Danger is `danger`, a brick red; success is `success`, an olive green. Both lean warm.
- On an item's page the type is a chip in the row of tags, words only: "Piece" on the highlighter, "Exercise" in `inkSecondary` on white with an `inkFainter` outline (T29).
- A list row shows the type as a small `inkSecondary` icon at the start of the grey line under the name, two notes or a dumbbell, with no highlighter: a name, one grey line and one fact on the right. With no grey line, the icon goes before the name (T46).

## Cards

- Group content on flat white cards (`cardFill`) with an 8 point corner (`radius-card`), no outline and no shadow. Under Increase Contrast every card gains an `inkFaintIcon` outline. See Card.
- Keep the thin outline on what is set or typed into: FieldCard, text boxes, tags, the metronome pill and stepper rings.
- Give each entry in a screen's top-level list a card of its own, `spacing-cardCompact` (12) apart, as the Library's items and the Practice home's sessions do.
- Draw a list inside a detail card, such as a piece's linked exercises, sections or variations, or the items in a session being built, as rows in that card with a `hairline` line (HairlineDivider) between them. A form's fields sit the same way.
- Inset content `spacing-card` (16) from the card's edge, or `spacing-cardCompact` (12) in a dense list. Space labelled sections `spacing-sectionGap` (32) apart, on a screen or in Today's keys, a label `spacing-controlGap` (8) above what it names, and controls `spacing-controlGap` (8) apart. The cards on an item's page sit `spacing-card` (16) apart; each has its name inside, except "Used in", whose label sits above its card.
- The small steps are named for their size: `spacing-xxSmall` (2) for a 2 point nudge, `spacing-xSmall` (4) for a label over its value, and `spacing-small` (6) for tags in a row.

## Controls

- The Start button on Practice and Build session sits on a solid bar: the page's own fade lined up with the screen, one `divider` line on top, no blur. It carries on behind the tab bar. That button alone is lifted, by `shadow-startEdge` and `shadow-startDrop`.
- A secondary action in words, such as "Change", "Add" or "Add a note", is plain `ink` at `label`, 15 medium (`plainAction()`), with a 44 point tap area.
- Draw a stepper and a single button other than the one primary MarkerButton in ink, on the card or row it changes, so it recedes behind that content.
- A stepper's minus and plus are ink glyphs inside thin circles, stroked one point in `divider`: about 32 points drawn, with a 44 point tap area. The value sits between them in Hanken Grotesk.
- Never put a white box, a filled panel or a sunken strip round a stepper's minus and plus, or round a single button. The one filled round button in a row of controls is the browse header's star: an ink outline star in a thin `divider` capsule when off, and a white star on a capsule filled in ink when it shows only priorities. A stepper that sets something for the whole screen, such as the session length on Practice, sits on one line on the paper with its label on the left, and stacks under the label only when the text is too large to fit.
- A header's round button is drawn 44 points across, its tap area and its drawn size the same: the Library's add is a solid ink disc, the Practice profile button the highlighter disc with the instrument on it.
- One rule sits under a page title, and none under the Library's filter row.
- A Library row shows its ScoreRing only once the item has a mark; an item with none shows no ring.
- The catalogue's own looks stay as they are. Choosing one of a few options is SegmentedPills: a white track with a hairline edge, the chosen pill filled in ink. Giving the session its overall mark is ScoreSelector, with its ink filled boxes.
- A text field keeps its white FieldCard or FormField look, so it reads as something you can type into.
- Split rows with a hairline divider (HairlineDivider); never box them.
- A stepper reads aloud as one adjustable control.
- A tempo is a drag value (DragValue): the readout in Hanken Grotesk with tabular digits, as the metronome sets it, with a faint up and down glyph, dragged up or down in steps, typed on a tap. No rings.
- A mark that carries information, such as a past week's bar or a tick for a session with no measured tempo, is `inkFaintIcon` or darker. `track` is only for what is empty.
- When last time's value is shown beside today's, a word tells them apart as well as `inkSecondary`.
- A small edit that belongs to the screen underneath, such as a key's tempo and note, opens in a BottomSheet rather than expanding a row in place.
- Rejected: white boxed buttons on a grey filled panel (#3004, T39 in [the design principles](design-principles.md)).

## Type

Hanken Grotesk for every word and every figure, with even-width digits where a number changes or lines up. Five sizes, and weight and colour carry the rest (T35):

| Size | Styles | For |
|---|---|---|
| 30 | `pageTitle` | The page title |
| 20 | `title`, `figureLarge` | A hero or the key picker, a score set today, a score not set today |
| 17 | `cardTitle`, `body`, `bodyMedium` | Card titles, body, fields and values, emphasis |
| 15 | `label`, `secondary`, `button`, `segment` | Labels, secondary lines and durations, buttons, pills |
| 13 | `small`, `smallMedium`, `badge` | Tabs, badges and chips |

Every label (a section's, a field's, a toggle's) is `label`: 15 medium in `inkSecondary`, sentence case, above what it names. A card's own title, inside the card, is `cardTitle` in `ink`, such as "Notes" on an item's page (T35). Nothing is set in capitals.

## Motion

- A screen appears at once, with its content settled. No fade, slide or stagger as it opens.
- At most one thing moves as a screen opens: the MasteryDial on Progress counts up, the big ring on an exercise's page draws in, and the "moved up" banner arrives on Session complete when a mark rose. On every other screen nothing moves, apart from the welcome, whose one short splash is T34 in [the design principles](design-principles.md).
- The player sits still while practice runs. Only the clock and the metronome move, and a key changes at once.
- Feedback on a press or a drag is separate: it answers the finger, not the screen opening. So are the iPhone's own movements between screens.
- Under Reduce Motion, show the settled state.

## Writing

Plain British English in sentence case. A button starts with a verb, in two or three words: "Start session", "Save session". The first run says what the app is in one line: "A notebook for your practice."

## Components

**Before drawing a screen,** build it from the components below. If one almost fits, the change starts on its page in the repo; never draw a one-off copy. Each component's page gives its purpose, when to use it and when not, its variants, the tokens it is drawn with, its accessibility rules and its code, with pictures from the app's snapshot tests. These are native SwiftUI components: the pictures are the real thing.

| Group | Component | What it is for |
|---|---|---|
| Layout | ScreenScaffold | Every top-level screen's chrome, safe areas and background |
| Navigation | TabBar | The four tabs along the bottom of the app |
| Navigation | ProfileBadge | The musician's instrument, the way into their profile |
| Surfaces | Card | The white surface every grouped block of content sits on |
| Surfaces | FieldCard | A form field with its label inside the card |
| Surfaces | FormField | A labelled text field in a form |
| Surfaces | BottomSheet | A short task over the current screen |
| Surfaces | ReflectionKeySheet | One key's tempo and note after an item, opened from its name |
| Surfaces | HairlineDivider | The 1 point line between rows |
| Actions | MarkerButton | The one call to action on a screen, in the musician's highlighter |
| Actions | SegmentedPills | Choosing one of two to five options in place |
| Actions | ScoreSelector | Giving a whole session its mark on the summary |
| Actions | ScoreStepper | Nudging a key's score from last time, or the session length, with minus and plus |
| Actions | DragValue | Setting a tempo or other number by dragging it up or down |
| Actions | WeekStrip | Picking a day of the week on the Practice home |
| Actions | AddRowButton | The full-width row that adds something to a list |
| Actions | SwitchRow | A setting turned on or off, inside a card |
| Actions | BrowseActionButtons | The star, sort, tag filter and search buttons of a browse header |
| Actions | OutlineButton | A small outlined offer under the content it changes |
| Actions | PlayerKeyControl | The key being played, which opens the key picker |
| Actions | MoveOnCard | A card under the player's pause button that moves on, naming where it goes |
| Actions | TickRow | A choice in a list, ticked or not |
| Text and labels | SectionHeader | A section's title with an optional action |
| Text and labels | SectionTitle | The grey label above a section, or a card's own bold title |
| Text and labels | FieldLabel | A field's label, in secondary ink |
| Text and labels | TagChip | A tag on an item, removable when editing |
| Text and labels | TypeBadge | Piece or exercise, on its own page |
| Feedback | GlobalBanner | An error or notice for the whole app |
| Feedback | FormErrorBanner | Why a form could not be saved |
| Feedback | MasteryDeltaToast | The celebration banner for the biggest rise in a mark |
| Feedback | PlaceholderContent | An empty screen or list, with what to do next |
| Progress | ScoreRing | A score from 1 to 10, or none yet |
| Progress | SegmentedProgress | Progress through a session's items |
| Progress | KeyRing | The player's timer ring, split into one arc per key |
| Progress | RecentSessions | An item's marks from its last few sessions, with the trend |
| Progress | MasteryDial | The average mark across the library, as a ring |
| Progress | ConsistencyBars | Minutes practised each week, as bars |
| Progress | MinutesUsedMeter | Minutes used against the session length, in words and as a bar |
| Lists | LibraryItemCard | A piece or exercise in a list, with its mark |
| Lists | SessionCard | One past practice session, with its time, items and what was played |

The Library screen card shows how they sit together on a real screen.

Where a component still falls short of its page, the page says so in one line naming the GitHub issue that settles it.
