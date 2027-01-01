# intrada Design Principles

> Guiding principles, not hard gates. When two pull against each other, or
> against the app, decide it and log it under **Open tensions & decisions**.
> Code and issues cite the T numbers: keep each number and its meaning. Tokens
> live in `ios/Intrada/DesignSystem/Theme.swift` and `.claude/rules/ios-ui.md`;
> on-screen words in [`tone-of-voice.md`](tone-of-voice.md); the design process
> in [`design-workflow.md`](design-workflow.md).

---

## Visual principles

- **Paper, ink and one marker**: the highlighter is the only bright colour,
  interactive colour on paper is ink (T24, T27).
- **Type is an icon on a row and a word on its own page**: two notes for a piece,
  a dumbbell for an exercise; on the page the word sits on a chip (T3, T29, T46).
- **Warmth bias in semantics**: brick red danger, olive green success.
- **One typeface for words and figures; five sizes, no capitals** (T35).
- **Reuse before creating; extend, don't clone.** Hand-rolled copies of a
  primitive are the top source of visual drift.

---

## Interaction principles

The app's job is to get the musician *practising*, not operating software.
Every screen is the shortest honest path to what they came to do, except at
the two moments where stopping to think *is* what they came to do.

### A. Spend friction deliberately

- **Friction is a tool, not a defect.** *Bad friction* (admin, setup,
  navigation, configuration): remove it ruthlessly, and rethink any admin
  flow that grows steps. *Good friction* (an intention just before an item, a
  reflection just after it): keep it (T1).
- **One primary action per screen.** One obvious, visually dominant next step;
  secondary actions recede.
- **Defaults beat configuration.** Every flow completes with zero setup.
- **Direct manipulation where the platform allows.** Prefer acting on the thing
  itself (swipe, drag, tap-to-toggle) over opening a form, always with a
  visible path beside it (T4).

### B. Simplicity — defer complexity, don't remove capability

- **Progressive disclosure.** The common path first; advanced options behind a
  sheet, "More" or Settings.
- **Reversible by default; confirm only the irreversible.** Reversible actions
  are instant, optimistic and undoable. Confirm only genuinely destructive,
  non-recoverable actions.
- **The app disappears during practice.** Strip non-essential chrome. The
  musician operates the music, not the interface.

### C. No clutter — easy to reason about

- **Content over chrome.** Maximise the share of the screen showing the
  musician's own data.
- **Glanceable, not just readable.** Decode by pattern, not by reading every
  label.
- **Consistency is a simplicity tool.** The same gesture means the same thing
  everywhere; every list to detail behaves the same. Novelty is a cost the
  user pays.
- **One concept per screen.** A second unrelated section usually means a
  second screen or a sheet.

---

## Open tensions & decisions

Each entry: the ruling, its status and its issues. Numbers are never reused.

### T1: Where friction belongs, admin vs intention and reflection

**DECIDED 2026-05-31.** Setup, planning and admin are bad friction. Setting an
intention just before each item and reflecting just after it are good friction,
kept on purpose, provided they are not padded with admin. Resuming a known
routine stays short (#760).

### T2: Mid-session configurability vs "the app disappears during practice"

**DECIDED 2026-05-31.** Mid-session editing of duration stays
**one layer down**, revealed by a deliberate gesture, never persistent chrome.
The default live-session screen stays bare. Config is reachable, not resident.

### T3: Decode-by-colour vs accessibility

**DECIDED (revisit) 2026-05-31.** **Colour is always an accelerator, never the
sole carrier of meaning.** Every type signal also carries a shape or text cue:
the word on a badge (T29), or a shape of its own on a row, which VoiceOver
speaks as the word (T46).

### T4: Direct manipulation

**DECIDED 2026-05-31.** The principle is **"the most direct affordance the
platform offers"**, with one hard floor: **no action may be reachable *only*
through a hidden gesture** (one named exception: T43's drag-only tempo).
Gestures (swipe-to-delete, long-press menu) are
accelerators on top of a visible, non-gesture path, such as the
action in the detail screen or a sheet, and offered to VoiceOver.
Audit: #761.

### T5: Content over chrome vs the visual identity

**DECIDED 2026-05-31.** Chrome earns its space on navigation and structural
surfaces. On content surfaces every element serves recognition, hierarchy or
navigation. The type bars went on 2026-12-23 (#3201) and the word on
2026-12-30 (#3278): a small icon says the type with less to read. Ornament
only: cut it.

### T6 — Reversible-by-default vs today's confirm sheets

**DECIDED (principle) + audit pending, 2026-05-31.** **Recoverable actions:
optimistic plus undo toast; only genuinely irreversible actions: confirm
dialog.** New destructive actions default to the undo path unless the loss is
unrecoverable. Existing confirm sheets need a per-action audit (#761).

### T7: Reflection capture vs "the app disappears during practice"

**DECIDED 2026-07-14.** Capture never costs flow: **mid-item capture is one tap
from the player, saves, and returns straight to the running timer; it never
forces an advance.** End-of-session reflection is structured (what improved,
what is still broken, what to target next), shown against the intention,
skippable, never a gate on saving. What is captured feeds forward and stays
re-readable: **a note the musician can never see again is admin, not
reflection.**

### T8: Segmented pills are inputs, not a second view of a list

**DECIDED 2026-07-15 (#1081).** Pills are for genuine **inputs**: an either/or
choice (`KindSegment`) or tag selection. **Do not add a pill row as a filter
over content already shown as a list on the same screen.** Let the rows carry
it.

### T9: Session builder: direct manipulation always on, Edit is bulk remove only

**DECIDED 2026-07-15.** Every line (block header, nested exercise, standalone)
is its own List row: long-press reorders outside Edit (static grip glyphs
advertise it), swipe removes, a tap opens its settings sheet with "Remove from
this session" (T4's floor). **Edit is bulk remove only.** The "include today"
toggle returns (#1101). A block moves by its header row; its exercises follow
on drop.

### T10 to T13: retired

Decided for the coach and retired with it on 2026-08-13 (#1344). The voice
rules from T13 live in [`tone-of-voice.md`](tone-of-voice.md).

### T14: The click starts on a tap and only then offers a tempo

**Superseded by T43 (#1627).**

**DECIDED 2026-08-19 (#1398).** An instance of T2. Tapping the tempo line
sounds a click at that tempo; only while it sounds does the row grow a
slower/faster pair. Stopping is the same tap.

- **The marking belongs to the target, not the click.** At rest the row reads
  "Andante · ♩ = 66"; once the tempo moves off the item's own it reads
  "♩ = 72" until the next item reseeds it.
- **The row always exists**, reading "Metronome" (V7, #1708) at a neutral 96
  when the item declares no number.
- The flat click and no-pulse rulings are superseded by T19.

### T15: The Practice hero carries the suggestion, not a play glyph

**DECIDED 2026-08-27 (#1082); superseded by T41.** Where a suggestion exists it is the hero: the
piece, why, its items with their reasons, and one `Start · N min`. "Build my
own instead" sits under it as the secondary (amended by T22 and T32).

- **One primary action.** Never a second card that also starts a session.
- **The header does not say when you last practised** (#1725, T25).
- **Suggest, never gate.** With no suggestion the hero is the plain one. Every
  reason string is the core's.

### T16: A tempo is recorded when it was measured, never as a default

**DECIDED 2026-08-27 (#1420).** **A tempo is recorded only with evidence
behind it:** the musician moved the stepper, or the click was sounding when the
play closed. Anything else is a default, and a default is not data.

- **The sheet does not change.** The stepper still pre-fills; an untouched,
  unmeasured number is not kept, with no banner. Dialling a silent click is
  not evidence.
- **The shell reports, the core rules** what counts as evidence.
- **Per play (#1761).** Each play is stamped from what the click was doing when
  it closed; a skipped item keeps no tempo. Contract:
  [`specs/exercise-variations.md`](../specs/exercise-variations.md).

### T17: The tempo trend reports what was played, and shows where it did not

**DECIDED 2026-08-28 (#1420, #1425).** Follows T16.

- **A session with no measured tempo breaks the line** (never a zero), with a
  tick below the axis; `7 of 9 sessions measured` carries the honesty.
- **Fewer than two measurements is not a trend** (`TempoTrendView.has_trend`,
  the core's); nothing measured draws no card (the shell's).
- **The scale is relative, with an 8 BPM floor; the chip is neutral**, never
  a success colour. The declared target is not drawn. The card is placed
  **directly under the Key/Tempo rows** for exactly this reason, on pieces as
  well as exercises, so the declared tempo and the measured ones are two lines
  apart.
- **The tempos recorded before T16 stay.** History from #1398 onwards contains
  click-prefilled defaults, and the chart will draw them. Accepted deliberately
  rather than filtered: nothing distinguishes them from the real measurements
  a user made with the click sounding, so any filter would need a cut-off date
  invented for the purpose and would delete genuine measurements alongside the
  noise.

### T18: On a piece, the exercise you write outranks the one the app suggests

**DECIDED 2026-08-28 (#1431).**

- **The musician's own exercise is the primary action and the card's only
  brand bar**; choosing an existing one is plain text beneath it.
- **Creating an exercise on a piece saves it already related.**
- **The chord-chart five are suggestions, offered second** (`From the chord
  chart`, never *curriculum*), in the Related exercises card, drawn as a
  control with the exercise tint because they create several library items.
- **The brand bar belongs to the empty state**; once the card holds exercises
  the action recedes to a footer.

### T19: The click can sound a subset of the bar, and then it must show the bar

**Superseded in part by T43 (#1627).**

**DECIDED 2026-09-02 (#1364, #1367, #1499;
[`specs/practice-instruments.md`](../specs/practice-instruments.md)).** Partly
reverses T14. Metre and pattern stay one or two layers down. The pass counter
it made resident went with #2791.

- **Screen budget.** The session timer sits in the top band as orientation,
  labelled apart from the item timer. The item's clock leads the screen and
  keeps its size and place; the words above it fold to make room (#3213).
- **A pattern never divides the tempo.** The grid keeps its rate; the pattern
  gates which beats sound.
- **The row never implies every beat.** Pattern dots, filled and hollow, never
  colour alone (T3).
- **The bar gets its own line under the tempo** while sounding, as a sunken
  pill with a settings glyph (#2139) that opens the pattern sheet, so T14's
  start/stop tap is never contested. On a bar too wide for the row, the pill
  tightens its groups, then drops the metre, before it overflows.
- **The metre is offered with an answer already in it**, from the piece; the
  grouping (3+2+2) is the accent pattern. Three presets cover nine cases in
  ten; "Other" opens beats-in-the-bar, the beat value and the grouping, so 5/8,
  7/8 and 9/4 are the same mechanism as 4/4 rather than a special case. Above
  six beats the grid takes one row per group, which reads as the shape of the
  bar and keeps every cell a real tap target.
- **A travelling ring on the dots, not a flash**, driven by the audio's clock,
  never a view timer that drifts.

### T20: The starred route is a text action under the hero, never a second button

**DECIDED 2026-09-05 (#981, #1540, #1544); superseded by T41.** Reads T15 forward: a star glyph
and "Practise your priorities" in secondary ink under whichever hero shows.

- **It showed only from Idle.**
- **Nothing starred, nothing offered**, derived before the library filter.
- **Two secondaries under one primary is fine; two primaries is not.**

### T21: Adding a piece captures what it can carry, in one pass

**DECIDED 2026-09-07 (#1390;
[`specs/one-pass-create.md`](../specs/one-pass-create.md)).**

- **The minimal form stays minimal.** Chart and exercises are two collapsed
  rows below the fields.
- **Nothing is written until Add.** Staged material is shell state; the core
  validates everything before it mutates anything.
- **What the form captures is the musician's own material, never the app's
  suggestions.** Generating the chart five at create time would be
  prescription wearing capture's clothes.
- **The chart sheet is extended, not cloned.**

Not settled: the edit path, per-bar parse feedback (#1387), the row wording.

### T22: "Build my own instead" opens the builder, and dismissal is never a one-way door

**DECIDED 2026-09-10 (#1617, #1618); superseded by T41.** Amends T15.

- **The tap does the thing it names:** it hides the suggestion and opens the
  empty builder.
- **Not a one-way door.** The plain hero then carries "Show suggestion", a
  secondary text action like T20's. `suggestionDismissed` stays shell-local.

### T23: A weak photo read dims the glyph, never the label

**DECIDED 2026-09-11 (#1458).** "From the photo" stays at `inkSecondary` in
both states, because text needs 4.5:1. Only the glyph dims, to `inkFaintIcon`,
which clears the 3:1 floor for graphics. VoiceOver speaks the weak state.

### T24: One marker on paper replaces indigo and serif

**DECIDED 2026-09-11 (#1676).** Paper, white cards, ink, 3pt corners, a faint
lift, and the highlighter as the one bright colour. Indigo and serif titles are
retired.

- **Interactive colour on paper is ink.** The marker is a fill, with ink on it
  (11.3:1), on primary buttons, the hero's start button, the swipe under
  page titles, the "Piece" chip on an item's page (T29), the sounding
  beats in the metronome settings (T44) and the key being played (T39).
  The hero and celebration toast are dark ink with the marker as accent.
- The type badge reads as one of the tags it sits beside, never a button
  (amended 2026-12-30, #3278).
  A check or outline stays ink for both kinds, because a pastel border on white
  misses the 3:1 WCAG sets for a control.
- The player stays light for now; a dark focus screen is #1679, and choosing
  your own marker is #1677.

**Amended 2027-01-01 (#2638), decided by the owner:** every page sits on one paper
fade pinned to the screen, the player included, and cards are flat white with no
outline or lift. Increase Contrast brings a clear outline back. Only the Start
button is lifted, on a solid bar of the same paper. Sheets stay flat paper.

### T25: The Practice greeting leads the subtitle

**DECIDED 2026-09-11 (#1690).** The subtitle under the Practice title reads
"Morning, Jon", and adds "No sessions yet" before the first session. It does
not say when you last practised (#1725). Morning is 04:00 to 11:59, afternoon
12:00 to 17:59, evening 18:00 to 03:59; the core owns the rule and the string (V6).

The way into the profile is the musician's own instrument icon on their
highlighter, top right of Practice: 36pt in the same 44pt target as the
Library's add button, a new marker-filled trailing style rather than the ink
one, read as "Profile" by VoiceOver. With no profile yet it shows the plain
note on butter. It is the only way in.

### T26: The reading scale sits at the platform's sizes, not below them

**DECIDED 2026-09-12 (#1723); sizes superseded by T35.** Reading sizes sit at
the platform defaults, not under them. **No size step is smaller than a
point**: a half-point change can render identically. Body text grows on the
body Dynamic Type curve.

### T27: Text ink drops most of its brown; the hero gradient keeps its warmth

**DECIDED 2026-09-13 (#1723).** `ink` and `inkSecondary` move to near-neutral,
both clearing AA with more margin. The hero's lower stop stays warm, a
deliberate two-tone read (now T33's). There is no terracotta accent: `accent`
is `ink`.

### T28: Header actions are native toolbar items; the page's own add and identity stay by the title

**DECIDED 2026-09-14 (#1868).** On iPhone, Cancel, Edit and the priority star
are system toolbar items with system type and tint, which gives them the glass
pill. The round "+" that adds to a page and the Practice profile badge stay
beside the large title as our own drawing. The bar is an opaque `paperTop`
fill with no seam.

**Amended 2027-01-01 (#2638):** on a page the bar has no fill, so the paper fade
runs behind it with no band. On a sheet it stays opaque `paperTop`, because the
sheet's content scrolls under it.

### T29: Section, field and tag each have one look; the type badge is a chip

**DECIDED 2026-09-15 (#1876); looks amended by T35.** Three label kinds:

- **A section** (replaced by T35) is named inside its card, with a count as
  "· 3" and Edit at the trailing edge.
- **A field label** (replaced by T35) is quieter than its value.
- **A tag** is a pill. The piece or exercise badge is a chip, first in the
  row of tags.

**Amended 2026-12-22 (#3213):** the player shows the type as a word under the
title, "Exercise, for Autumn Leaves", so the clock and the key lead.

**Amended 2026-12-23 (#3201), decided by the owner:** the badge sits on the item's
own page only; the coloured stripe on rows is gone.

**Amended 2026-12-30 (#3278), decided by the owner:** the badge is a chip the size
of the tags beside it, words only: filled with the highlighter for a piece, white
with a darker outline for an exercise. A row shows the type as an icon (T46).

### T30: The banner has two tones, and grey means it worked

**DECIDED 2026-09-22 (#1325).** `GlobalBanner` has two tones:

- **Danger**, for a refusal or failed write: `danger` on `dangerBanner`, the
  warning triangle, no success haptic.
- **Notice**, for something that worked but needs a word: `inkSecondary` on
  `cardFill`, a hairline underneath, the info circle; the success haptic stays.

Both can stand at once, error on top, each dismissed on its own.

### T31: Not played is said by a colour step, never a fade

**DECIDED 2026-09-24 (#2032, #2033).** Following T23, words stay readable and
only the glyph dims. The status line ("Saved for next time", "Not played") is
`inkSecondary` at full strength; the title steps from `ink` to `inkSecondary`;
the hollow dot is `inkFaintIcon`. The earlier score in a mastery change and
future days in the week strip take `inkSecondary`; the paler colours they used
are deleted.

**Amended 2026-12-31 (#3198):** on the dark celebration banner the step is a
colour too: the earlier score is `celebrationInk` at `IntradaOpacity.secondary`,
never faded with a modifier. A suggestion already added keeps its row at full
strength: the title steps to `inkSecondary` and its tick to `inkFaintIcon`.

### T32: The hero carries today's plan, and Start plays it

**DECIDED 2026-10-01 (#57, #999); superseded by T41.** Amends T15: with a preferred length the
suggestion is a plan of several blocks, and Start plays it in one tap.

- The eyebrow reads "Today's plan" with no minutes; the count line carries
  items and minutes.
- The lead block keeps its rows and reasons; later blocks are one line each.
- "Change it first" opens the builder with the plan in it, beside "Build my
  own instead"; with T20's action, three secondary text actions sit under one
  primary, never a second filled button.

### T33: The hero's ground follows the musician's colour

**DECIDED 2026-10-01 (#1877).** The Practice hero and Up next card fade from
ink to the highlighter's hue at 22% lightness, so the light text, reason lines
and highlighter button keep contrast for every swatch; a test holds the three
floors. Butter keeps the original brown.

### T34: The first run teaches by doing

**DECIDED 2026-09-24 (#2121).** A new musician learns by making their first
session.

- **One welcome, then the work**: one screen, set up a profile or skip, no
  tour. **One short splash ahead of it, once** (#2277). It plays only on the
  launch that opens the welcome, a tap skips it, and Reduce Motion fades the
  welcome in instead, so it never stands between a returning musician and
  their practice.
- **No sample content** (T21); example content is #2115.
- **The Start here card ticks from the musician's own data**, never stored.
  Built means a session has started.
- **Musicians who already use the app never see the welcome**: it needs an
  empty library, an empty history and no saved profile, as well as not having
  been dismissed. The Start here card stays until a session is marked.

### T35: Five sizes, sentence case, and one place for a field's label

**DECIDED 2026-10-03 (#1881, settling #1729 and #1907).**

- **Five sizes.** 30 page title; 20 hero or key picker; 17 card titles, body,
  fields and emphasis; 15 section titles, field labels, secondary lines and
  buttons; 13 tabs, badges and chips. Weight and colour carry the rest. No
  screen passes a size; only the timer, tempo readouts and score and mastery
  numerals are sized by their dial or readout.
- **Every label looks the same.** Section titles, field labels and toggle
  titles are 15 point medium in secondary ink, sentence case
  (`IntradaFont.label`; `SectionTitle` and `FieldLabel`), at the top of what
  they name. Values are 17 point in full ink. The dark Practice and Up next
  cards keep light labels. Replaces T29's small capitals.
- **A field's label sits inside its card, above the value** (`FieldCard`,
  `FieldLabel`), on every form and sheet. A read-only fact row on a details
  screen keeps label left, value right.
- **Figures are Hanken too**, with even-width digits where a number changes or
  lines up (2026-12-30, #3125; replaces DM Mono for figures).

**Amended 2027-01-01 (#2638), decided by the owner:** a card's own title, inside the
card, is 17 point semibold in ink, so a card with no outline still has a clear
start. It is asked for by name (`SectionTitle(_, .inCard)`), never given to
everything in a card.

- **Bold:** Notes, Photo, Chord chart, Related exercises, Measured tempo, Recent
  sessions, Overall mastery, Start here, How it went, Format and Send feedback.
- **Grey:** every title above a card, every field's label, a chart's section
  letters, "From the chord chart", "Session in progress", and "New" and the list's
  heading in the exercise picker.

### T36: Android behaves like Android, and looks like intrada

**Withdrawn 2026-11-20 (#2924)** with the Android app; the ruling is on the
tag `android-paused-2026-11-20`.

### T37: One catalogue says how every component looks

**DECIDED 2026-10-13 (#2620).**

Every component the screens are built from has one page in
`design/components/`: what it is for, when to use it and when not, its parts,
variants, states, behaviour, content and accessibility, with pictures from the
snapshot tests. The page comes first: a change to a
component changes its page, then the SwiftUI version, then its pictures, in
one PR. Where the audit found several looks for one job,
the page picks one. `just check` fails when a page and the code disagree on a
file, a symbol or a picture. Rejected: a published design system as the source
(two places that each look like the truth) and a hosted docs platform (no
check against native code, and a cost).

### T38: SwiftUI options are the design surface; a canvas draws on tokens and icons from the code

**DECIDED 2026-10-15 (#2698, #2700).**

The code stays the kit the apps are built from. SwiftUI options built from
the real components are the design surface, and an optional Claude Design
canvas draws on tokens and icons made from `Theme.swift` and the kit's own
vector drawables by `just sketch-kit`. A built screen passes
`scripts/check-theme-values.sh`, so what was sketched on the tokens is built
on them. Rejected: a full web kit of every component, checked against the code
(too much to keep true for one person), and Figma (a second source and a cost).
On 15 October 2026 the kit also held phone frames and web copies of five
components; the amendment below retires them.

**Amended 2026-12-04 (#3093).** The web copies of the five components and the
published design system with its refresh are retired. SwiftUI options from the
real components are the one design surface, and a canvas is an optional
sketchpad that is never signed off. The tokens and icons made from the code
stay for the canvas.

### T39: Steppers and single buttons are unboxed ink; a stepper's signs sit in thin rings

**DECIDED 2026-11-25 (#3018, #3004).**

A stepper, and a single button other than the one primary `MarkerButton`, is
drawn in ink on the card and recedes behind the content it changes. A
stepper's minus and plus are ink glyphs in thin circles stroked one point in
`divider`, about 32 points drawn with a 44 point tap area, and the value
between them is in Hanken Grotesk. No white box, filled panel or sunken strip goes
round a stepper's minus and plus or round a single button, and rows are split
by a hairline divider, not boxed. The catalogue's own looks stay: choosing
one of a few options is `SegmentedPills` (a white track, the chosen pill in
ink, as in T24) and giving a mark is `ScoreSelector` (ink filled boxes). A
text field keeps its white `FieldCard` or `FormField` look so it reads as
editable; the owner asked for this on 25 November 2026. A stepper reads aloud
as one adjustable control. A score set today is the number alone, bold and
in ink; any other score has a word under it, is lighter and grey, and is set
as shown by a tap on it (amended 2026-12-30, #3125). A small edit belonging to the screen underneath
opens in a `BottomSheet` rather than expanding a row in place, as an entry is
edited; the owner chose this on 25 November 2026 for #3004. The written rules are the Controls
section of `docs/design-language.md`. Rejected: bare signs (a minus
reads as a dash), one filled strip per control (brings back the panel), and
white boxes (heavier than the content).

One exception, the owner's choice on 3 December 2026 (#3010): the player's
move on card (`MoveOnCard`) is boxed so it reads as something to tap, and once
a key's share is up it takes the highlighter fill with ink on it. This adds
the move on card to the places T24 lets the marker fill.

**Amended 2026-12-22 (#3213):** the key being played (`PlayerKeyControl`) takes
the highlighter fill until its time is up, then the move on card takes it, so
one thing on the player is bright at a time.

**Amended 2026-12-13 (#3212):** a stepper that sets something for the whole screen, such as the session length on Practice, sits on the paper on one line with its label.

**Amended 2026-12-31 (#3198), the owner's choice:** the star in a browse header
(`BrowseStarButton`) is the one filled round button in a row of controls. On,
its capsule fills with ink under a white star, like the chosen pill in
`SegmentedPills`; off, it is an ink outline star in a thin `divider` capsule.

### T40: A score left unchanged keeps last time's, taken as agreement

**DECIDED 2026-11-25 (#3004).** Each key on the item-complete sheet starts on
last time's score for that key. If the musician saves without changing it, that
score is saved for today, read as them agreeing with it, so nobody has to tap
the number to keep it. A key never scored before starts on a suggested score
(the item's other keys averaged, else 5), and left unchanged it saves that
suggestion, so every key played gets a score. Time against each key is logged
either way.

This differs from T16 on purpose. A tempo is recorded only when it was measured,
because a stepper the musician left alone says nothing about the speed played.
A score is the musician's own judgement, and seeing last time's and leaving it
is a judgement too.

### T41: Practice asks how long you have and fills that time

**DECIDED 2026-11-26 (#3007).** Supersedes T15, T20, T22 and T32. Practice
opens on one choice, the session length, and the core fills it with a warm-up
then priorities then what is going cold, then the rest of the library, most
overdue first, each at its usual minutes. Start
session plays that plan and names the length the clock counts. Amended
2026-12-06 (#3112): Start, here and in the builder, first fits the timed rows
to the length, trimming when over and stretching when under, and leaves
untimed rows alone; an under plan with an untimed row is not stretched, so the
spare minutes are that row's room; an over plan offers "Make session N min" before Trim to
fit. Rows stop at one minute, so a plan still over after trimming raises the
length to its total, up to the longest session. This replaces the Up next hero,
the "Practise your priorities" text action, "Build my own instead" with "Show
suggestion", and "Change it first": any change to the plan opens the session
builder filled with it. The length is a `ScoreStepper` in the clock
font at 32 point that can also be typed, picked on 2026-11-26.
The warm-up slot takes the neediest item marked for the warm-up, so a starred
one wins it; another warm-up item joins the rows only when starred or going
cold (#3015).

### T42: One ranking decides what needs practice, and says why

**DECIDED 2026-11-26 (#3015).** Amends T41. Every suggestion of what to
practise comes from one place, `crates/intrada-core/src/ranking.rs`, and
nothing else in the core orders practice material. It ranks by ordered rules
instead of a weighted score:

1. Starred first.
2. Then the most overdue: going cold or cold first, by the days since it was
   last played divided by the gap it can bear, then never played, then fresh.
3. Then the lower score.
4. Then the title as the Library files it, then the id.

An item is as much in need as its neediest key or variation, or its own
record when it has neither, so a key scored 3 a fortnight ago lifts its
exercise. An unplayed key or variation takes its item's last played date
and returns, and the item's score where it has none, so only keys and variations actually
played lift an item above its own record. Any play that is not a stray tap
counts as played, scored or not.
Each row says the rule that placed it, in plain words: "a priority", "G major,
2 weeks ago", "going cold after 3 weeks", "not practised yet". Variations are
hidden (#3201), so an item one of them placed gives its own last date (#3204). A
planned session plays the warm-up first, then by need, as `plan::fill` lays
it out; a variety rule would go in `plan::fill`.

| Rule | Research | Strength |
| --- | --- | --- |
| A gap before something is due, longer for a better score and for each return | Spacing effect (Donovan and Radosevich 1999; Cepeda et al. 2006); expanding gaps from schedulers not validated for music | Strong in general, the numbers are an informed guess |
| A fixed, visible rule over one learnt from one person's history | Fitted schedulers need about 1,000 reviews to beat their defaults (`docs/research/space-layer.md` §6) | Strong for the decision |
| Lower score first among the equally overdue | Deliberate practice aims at specific weaknesses (Ericsson 1993; Macnamara 2014) | Framing only |
| Starred first | The musician decides what matters; the app suggests | Principle |
| Every row says why | A suggestion that cannot explain itself loses trust (#3015) | Product aim |
| No interleaving yet | Music studies are mixed (Carter and Grahn 2016; Stambaugh 2009, 2010) | Mixed, deferred |

To tune it, change the numbers in the `tuning` block at the top of
`ranking.rs`: the gap by score, the bonus for returns, and the multiples of the
gap at which something goes cold. Library sort, recently practised and the
Progress lists order things for browsing and stay outside it.

### T43: The click is one start pill with a settings button beside it

**DECIDED 2026-12-04 (#1627).** Retires T14, folds T19's beat row into the
pill, and names an exception to T4.

- **T14 is retired.** The time signature and which beats sound are reachable
  before the click starts, from a round settings button beside the start pill.
  The slower and faster buttons are removed.
- **T19's beat row folds into the pill.** Stopped, the pill reads an outline
  play disc, the time signature, a thin divider, then the marking and tempo.
  Sounding, it reads a stop disc, the beat dots, a divider and the tempo, with the
  same outline and no fill (amended by #3213). The row keeps one height, so starting the
  click moves nothing below it (closes #1737). Past six beats the dots become
  one per group; a marking too long for the line ends in an ellipsis and the
  tempo number always shows.
- **T4 exception.** Tempo is set by dragging the pill, cued by the up and down
  arrow, with VoiceOver's swipe as the other route. No action is reachable only
  by a gesture except this one, on the owner's word.
- **T39 exception.** A lone ringed button is allowed for the settings button.
  The play and stop disc is an outline so pause stays the one dark disc on the
  player.

### T44: Sounding beats in the metronome settings are filled with the highlighter

**DECIDED 2026-12-04 (#3120).** The beat circles in the metronome settings
showed a lot of black, because a sounding beat was filled with ink. A sounding
beat now fills with the musician's highlighter, with ink on its number (11.3:1
on butter). A silent beat stays a card fill with a hairline outline.

- This extends T24's list of where the highlighter may be a fill. It stays a
  fill with ink on it, never text or an outline.
- The highlighter marks what is on, so the circles read as selected at a glance
  without the weight of ink. The stepper beside them is untouched.

### T45: One tick for every choice in a list

**DECIDED 2026-12-23 (#3201), by the owner.** A chosen row shows a filled ink
circle with a tick; a row not chosen shows an empty circle, never a plus or
nothing at all (`TickMark`).

- The circle sits on the left in a plain list, and on the right of a row that
  shows a piece or an exercise.
- The tick is the only sign of a choice: the row gains no outline.
- The tick on a highlighter swatch, the Start here progress ticks and the
  system tick in the Library's filter menu are left as they are.

### T46: A list row is a name, one grey line and one fact

**DECIDED 2026-12-23 (#3201), by the owner.** Rows in Library, Practice, Build
session and Add to session had up to five lines, and were hard to scan.

- **The name** carries a star when the item is a priority.
- **The grey line** starts with the type's icon, then the one thing that screen
  needs: the composer, why the plan chose it, or how many keys (`RowHeading`).
- **The fact on the right** is the mark, the minutes or the tick.
- **Everything else** is a tap away on the item's page: key, tempo, tags, linked
  exercises, the warm-up. The highlighter stays off rows.
- **Practice adds one line**, today's keys, because tapping it changes them.
- **Given up:** seeing key and tempo while scrolling the Library.

**Amended 2026-12-30 (#3278), decided by the owner:** the word at the start of the
grey line made pieces and exercises look alike. A small grey icon takes its
place: two notes for a piece, a dumbbell for an exercise.

- **A row with no grey line** carries the icon before its name, never alone on a
  line of its own.
- **Every row shows it**, a list of one type included, so its meaning is learnt.
- **Turned down:** pills and highlighter chips on rows, bigger icons at the side.
- **Given up:** the type spelt out on a row. The item's page and the filter menu
  still say it, and so does VoiceOver on every row.

### T47: The Library opens on pieces, last played first

**DECIDED 2026-12-30 (#3283), by the owner.** The Library mixed pieces and
exercises, newest added first, so yesterday's piece could be far down the list.

- **It opens on Pieces**, last practised first, or on All with no pieces yet. A
  sort the musician has chosen is kept.
- **A new item counts as played the day it was added**, so it starts at the top
  and slips down as other things are played (decided 2026-12-31).
- **The line under the title counts both types**, so exercises are never
  forgotten behind the filter.
- **A search looks through both types**, then goes back to the filter it left.
- **Adding an item moves the filter to its type**, so it is not
  hidden behind the other one.
- **A picked filter stays** until the app next starts.
- **Given up:** seeing exercises the moment the Library opens.
- **Turned down:** two lists on one screen, and planning tools in the Library,
  which belong to the Plan tab.
