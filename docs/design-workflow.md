# Design in the Intrada workflow

Owner: Jon. Last checked against the code on 16 Dec 2026.

Every new screen starts from a design brief, is drawn as two or three options
in SwiftUI from the real components, picked by Jon, reviewed once by a fresh
design reviewer, and built from the picked option. SwiftUI is the one design
surface. The repo stays the source of truth.

## Who owns what

| Thing | Lives in | Why there |
|-------|----------|-----------|
| **Tokens** | `ios/Intrada/DesignSystem/Theme.swift` | One source the app and the canvas tokens read (#2603). |
| **The written look** | [`docs/design-language.md`](design-language.md) | What the design reviewer checks an option against. |
| **Components** | `design/components/<Name>/README.md`, with snapshots from the app | `just check` fails when a page and the code disagree (T37, #2620). |
| **Canvas tokens and icons** | `design/sketch-kit/`: `tokens.json`, `tokens.css` and icons | Made from the code by `just sketch-kit`, so a canvas draws on the real look (T38). |
| **A screen being designed** | Its SwiftUI options on a branch, linked from the issue | A build session finds it from the issue without asking. |
| **A screen that has shipped** | The app and its snapshot tests | A mockup goes stale the day the build merges. |

## The route

1. **Plan.** A UI issue's approved plan, posted to the issue, names the screens that need
   options. A screen made only of catalogue components on an existing pattern
   can go straight to the build; the plan says so.
2. **Design brief.** Before anything is drawn, a few lines on the issue under
   the heading "Design brief": what the musician is doing at that moment
   (often at the instrument, hands busy, between plays), what the screen or
   control is for, the existing screens it sits beside, the design principles
   in play, and how it should feel. Every later step reads it, since an
   option can pass every token check and still be wrong for the moment it is
   used in (#3018).
3. **Canvas, optional.** For a wild idea only. A session starts a Design
   canvas with the Artifact tool's Design type and attaches `tokens.css` and
   the icons from `design/sketch-kit/`, plus the font files from
   `ios/Intrada/Resources/Fonts/` at `fonts/` beside `tokens.css`, or the canvas
   falls back to system fonts. Parts are drawn freehand and named
   after the catalogue component they stand for. A canvas is never signed off
   and never built from: Jon says which idea is worth drawing in SwiftUI.
4. **Options in SwiftUI.** Two or three options in one debug only file,
   `ios/Intrada/Sketches/<Name>Sketch.swift`, wrapped in `#if DEBUG` because
   the app target takes in the whole folder, from the real catalogue
   components, keeping the principles the brief names as written in
   `docs/design-language.md`, with fixture data and no core changes; an
   option that breaks one says which on the page, so the review after the
   pick finds matters of taste, not rule breaches (#3099). One `#Preview` per
   option and state (empty, error, the longest content). Pictures come from
   `RenderPreview`; with no Xcode tool server, from one snapshot test at
   `ios/IntradaTests/<Name>SketchSnapshotTests.swift` (`just
   ios-snapshots-record <Class>`, see `docs/ios-testing.md`). They go on one
   Artifact page beside a snapshot of today's neighbouring screen, linked
   from the issue as "Waiting for Jon's pick". Real components show real
   sizes: a canvas hid that the #2794 number buttons were 32 points tall, not
   the 20 drawn. A control the catalogue lacks goes through "A new control"
   first. Keep one design session with the file open and redraw with live
   previews, since a fresh agent per small change rereads the docs and
   rebuilds the app (#3004).
5. **Jon picks.** He sees the raw options first. Recorded on the issue as
   "Option B picked on YYYY-MM-DD", or a note that sends it back.
6. **Design review of the picked option.** A fresh `design-reviewer`
   (`.claude/agents/design-reviewer.md`, Opus, medium) that did not draw the
   options reviews only the picked one against the brief and the written
   language. A fix that keeps the look is made and noted on the page; a fix
   that changes the look goes back to Jon.
7. **Build** on the same branch: the picked option becomes the screen, from
   catalogue components and theme values only (`scripts/check-theme-values.sh`
   fails a typed colour or spacing number). The sketch file, the unpicked options and
   their snapshot tests, and their images under `ios/IntradaTests/__Snapshots__/` go in the same
   commit as the real screen and its snapshots, or `scripts/check-snapshots.sh`
   fails on an orphan image. The sketch is never merged as it stands.
8. **Jon's word on the screenshot.** "Eyes before ready" in
   `.claude/rules/ios-ui.md`.

### A new control

A control the catalogue lacks is designed as a catalogue component before any
screen uses it. Its page starts from `design/components/_template.md` with
`status: proposed`; two or three looks are drawn in one sketch file as in
step 4, and its front matter names the sketch file and snapshot until the
build replaces them. Jon picks a look, recorded as "Look B picked on
YYYY-MM-DD", then the design reviewer reviews that look as in step 6. Only
then does a screen draw it. A control that ships once is copied as precedent,
so its look is chosen before it ships (#3018).

## Changing a component

A change runs in this order, in one PR (#2620, T37):

1. **The page.** Change `design/components/<Name>/README.md`: an agent drafts,
   Jon approves the words. A new component starts from `_template.md`, a row
   in the index and a row in the component table in
   [`docs/design-language.md`](design-language.md), and reaches step 2 only
   with its look picked through "A new control"; approved words alone are not
   enough.
2. **SwiftUI.** Change the iPhone component.
3. **Snapshots.** Record the pictures the page names, and look at them.
   The page's pictures and the index thumbnail are generated from its
   `ios_snapshots` line: run `just component-pictures`.
4. **`just check`.** `scripts/check-components.sh` fails when a page and the
   code disagree on a file, a symbol or a snapshot, and
   `scripts/component-pictures.py --check` when the pictures are stale.

A new icon needs an `ic_*.xml` vector drawable in
`design/sketch-kit/drawables/`. A new token goes into `Theme.swift` in the
same PR, before any screen uses it, with its usage note in
`design/sketch-kit/token-notes.json` and its swatch in
`TokenSwatchSnapshotTests`. A changed token runs in this order:

1. **The theme.** Change the value in `Theme.swift`, and its note if it is no
   longer true.
2. **Canvas tokens.** Run `just sketch-kit`, which rewrites `tokens.json` and
   `tokens.css`; `just check` fails when they are stale.
3. **Snapshots.** Even a small shift fails every snapshot that shows the
   colour: a slightly deeper `danger` failed 6 on iPhone (#2772). Run `just
   ios-test`, re-record the failing classes together with `just
   ios-snapshots-record <Class>...`, then look at each new picture.
4. **`just check`.**

## Explorations

Work on the app's overall look that is not one feature lives in
`design/explorations/`. It is never a mockup to build against: a direction Jon
chooses becomes tokens and component pages first, then screens.

## Motion and dark mode

Named motion tokens live in `Theme.swift` (`IntradaMotion`). Under Reduce
Motion every reveal renders its final state with no animation (#2239). Motion
earns its place only when it carries meaning: progress, a change of state, a
celebration. Light is the default; dark mode is parked until after MVP, and the
"After dark" section of `design/explorations/Intrada Concepts.dc.html` shows
the tokens invert cleanly.
