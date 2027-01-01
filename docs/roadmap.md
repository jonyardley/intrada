# intrada: roadmap

*What gets built next, and in what order. The current phase is the Now milestone in
[the ranking](#the-ranking); what is being built right
now is `just status`, the
[project board](https://github.com/users/jonyardley/projects/2) and the
[open issues](https://github.com/jonyardley/intrada/issues). How issues, epics
and releases are organised is in [`how-the-work-runs.md`](how-the-work-runs.md).*

## Direction

intrada is a practice notebook. **The musician decides what matters; the app
decides where today starts, keeps the record honest and can always be
overruled** ([`VISION.md`](../VISION.md), 2026-09-30).

Capturing material is done, and v0.16.0 to v0.18.0 put pieces in sections and
variations and showed their marks back (#50); sections were removed in v0.19.0
(#2767). **The goal from 2026-10-13 is
1.0: intrada public on the App Store, used daily by musicians
who have never met its maker.** The order: make the data model sound, simplify
practice, give the app one look, find standards by title, build Progress, Plan and reflection, get
every tab to where it is used daily in anger, then sync and release. Sync comes after everything that
adds to the record, because every change to the record after it ships has to be
migrated on every device.

## The ranking

There is one sequence of milestones and no parallel streams. Where this list and an
issue's [horizon label](how-the-work-runs.md#horizons) disagree, this list
wins.

### Now: v0.21.0 One look

**One look on iPhone: the same tick, card, sheet and words on every screen, easy to read and easy to tap.** iPhone only.

Which release is out is not written here; `gh release list` marks it (#1932).
Each release's write-up is its
[GitHub release](https://github.com/jonyardley/intrada/releases), from v0.12.0
on.

- **Finish all of it before the jazz work** (epic #3194), so the new jazz
  screens are designed once, in the final look: pieces and exercises told
  apart at a glance (#3278), readable faint marks (#3198), even spacing
  (#2706), one typeface (#3125), then the paper fade and flat cards (#2638).

### Next, in order

Jazz comes first from 30 December 2026 (#3280): standards by title moved up
from the release before sync, and Progress gained a grid of tunes by key.

1. **v0.22.0 Find a standard by title** (#2723): type "autumn", tap the tune,
   and its composer, key and time signature fill in. The list is built (#2719);
   the design (#2721), the search (#2720) and the iPhone screen (#2722) follow.
2. **v0.23.0 Progress, redesigned**: the four-week look back decided on
   2026-10-04 (#1787), core first (#2375), then the screen (#2376), designed
   together with a grid of tunes against the twelve keys (#3281). What moves out
   to make room is decided when the release is planned: the variation stories
   (#2377, #1793, #1794) are the likely ones.
3. **v0.24.0 Plan, in place of Routines**: the fourth tab becomes Plan, the
   week's practice set, and a routine becomes a saved plan (#2579, specified in
   #2622). The week is set by hand or captured from a lesson (#2621, #1926),
   and today's plan starts from it (#2180, #2185). The lesson trial (#1927) and
   research note (#1928) feed the spec.
4. **v0.25.0 Intentions and reflections**: the aim set before playing and the
   note made after, typed or recorded (#2623, #69), with Session complete
   redesigned around them (#1976, #1369, #1728).
5. **v0.26.0 Every tab in daily use**: a written bar per tab, met (#2578), fed
   by three new musicians trying the first run (#2120), the welcome's next pass
   (#2296) and example content (#2115), with the player basics (#1002) and
   Library housekeeping (#45, #1811).
6. **v0.27.0 Sync and safe keeping**: iCloud sync between iPhone and iPad
   (#2353) on the settled record, and export and restore (#2624).
7. **v0.28.0 Release candidate**: a build a tester can trust on the App Store
   (#1982), a way to ask for help (#2369, #2625), and the privacy policy and
   App Store listing (#2626).
8. **1.0.0 Public on the App Store** (#2628).

### Off the milestones

- **Upkeep, picked up when it blocks**: the iOS test gates (#1981), the agent
  harness (#1983), its usage costs (#1849) and a core that is easy to change
  (#1995). An item joins the current milestone only when it stops that
  milestone shipping.
- **Android was removed** on 2026-11-20 (#2924), after a pause from
  2026-11-14 (#2860). Its last state is on the tag
  `android-paused-2026-11-20`; a restart begins there, by catching it up to
  the core.
- **After 1.0, roughly in this order**: know what to practise next (#1978),
  practise an exercise in its keys (#1970), make it yours, part two (#1980),
  what the audit leaves of one look everywhere (#1979), and chord charts
  (#2025), parked until the design is reopened.

## Three pillars

Specs and designs divide a musician's practice into three parts:

- **Plan**: deciding what to practise, before the instrument comes out.
- **Practice**: playing while the timer runs, with the app out of the way.
- **Track**: seeing the practice working afterwards.

## Platform

intrada is a native SwiftUI app for iPhone on a Rust core, and keeps
everything on the phone. There is no web app and no
sync yet: the server that once carried sync was removed (#1746), and iCloud
sync between iPhone and iPad (#2353) with export and restore
(#2624) is planned for v0.27.0.

## Open questions

1. **How does today's plan share its time** between the teacher's week, starred
   items and cold ones, and does it show why each item is there (#2185)? The
   Plan spec (#2622) answers it, once one-tap start has been lived with and the
   lesson trial (#1927) has reported.
2. **When do teachers get features of their own?** Sharing plans or suggesting
   items could come before anything smarter. Capturing what the teacher set
   (#267, #2621) solves the musician's side without any teacher-facing
   screens.

Answered questions (the metronome, offline-first storage, tempo on a mark,
goals, lessons and photo storage) are in this file's git history.
