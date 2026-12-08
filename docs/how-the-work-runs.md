# How the work runs

How issues, epics, the board and releases are organised. What to build is in
[`roadmap.md`](roadmap.md); what is in flight is `just status`.

## Labels

Every issue a person or an agent opens carries a horizon and a kind (`bug`,
`ux`, `architecture`, `accessibility`, `documentation`, `ios`,
`security` or `epic`). `just issue-open` refuses one without both (#2696).

| Label | Purpose |
|-------|---------|
| `layer:capture` / `:plan` / `:space` / `:show` / `:guide` | The vision's five layers; `:space` is the Nudge layer |
| `horizon:now` / `:next` / `:later` | Rough timing, defined under [Horizons](#horizons) |
| `bug` | The app does something other than what it was built to do; a thing never built is not a bug |
| `documentation` | Docs, templates and the harness |
| `architecture` | Technical debt and infrastructure |
| `ux` / `accessibility` | Cross-cutting work on how the app feels and who can use it |
| `security` | Security-relevant |
| `ios` | Work on the iPhone app |
| `epic` | A body of work whose issues are its sub-issues ([Epics](#epics)) |

### Horizons

- **Now**: a real musician hits a wall *because* this isn't built.
- **Next**: a real musician notices it's missing after a month of use.
- **Later**: the app could live without it for a year.

Where a horizon label disagrees with the roadmap's ranking, fix the label.

## Epics

Issues sit at three levels. An **epic** is a goal a musician can try on the
phone, and it owns the order of its stories: the walking skeleton first, the
thinnest version that works end to end, then the stories that thicken it. A
**story** is "As a musician, I want to do this, so that reason", with two to
four checks, each tried on the phone and written "When I ..., I see ...". The
**plan** is how: files, lanes and estimates stay in the plan comment, never in
the story. The next piece of work is picked from an epic, never from the flat
list; `just status` shows each open epic's done count and next unclaimed
story.

- **Ready**: the checks are written and the story is sized at one pull
  request, about 400 added lines or less, tests included. Over that, split
  first. Double the estimate before judging it against the cap, because last milestone's
  estimates ran at half the real size.
- **Done**: merged, and its checks pass on a phone or simulator, with
  screenshots.
- **File only two or three stories ahead** of the one being built; later ones
  are a line each in the epic.
- **What earns an epic**: three or more stories that ship as separate PRs in
  an order worth writing down. A layer or journey label is only a filter.
  Tidy-ups with no order stay single issues.
- **Membership is a GitHub sub-issue**, attached with
  `just epic-add EPIC N...` in working order; `just epic-move` takes an issue
  from the epic that holds it. A checklist in the body does not count. The
  parent carries the `epic` label, and no epic sits under another. One parent
  per story; where two epics fit, the one that says when to build it holds the
  story and the other names it in prose. An audit epic keeps its findings
  until it closes.
- **The body** follows `.github/ISSUE_TEMPLATE/epic.md` or `story.md`. The
  epic's title names the outcome, with no "Epic:" prefix. #1967 is the model.
- **Horizon stays on each story.** The epic carries its children's nearest.
- **Closing**: the session that closes the last story closes the epic in the
  same turn, after checking the body for work that never became an issue. An
  epic never closes with stories open. When the direction changes, Jon closes
  it with a comment naming where the rest went.

## The board

The [project board](https://github.com/users/jonyardley/projects/2)'s columns
are workflow states: Backlog, In Progress, In Review and Done. Labels filter.
**The milestone is the release**: everything meant for the next release carries
its milestone. A `Priority` field (P0, P1, P2) ranks issues that share a
horizon. `just status` lists open issues, bar epics, by horizon, then Priority,
then oldest first, and never shows an epic's own order, which is read from
the epic. "Next" on a milestone is its highest Priority among open stories, bar
epics; among equals, an epic's next story before a one-off, the older epic
first. "Next" on one epic keeps that epic's own order. The owner's approval of
the plan comment is the go.

## Changing the harness

Rule, skill, agent, hook and settings changes land together in a weekly change, due once 5 retro picks are queued and 30 pull requests have merged across all jonyardley repos, shown at session start in every project by the global setup: see [the guide](https://github.com/jonyardley/conductor/blob/main/docs/claude-code/weekly-change.md).

## Cutting a release

A milestone is one headline plus whatever rides along. **Cut when the headline
works on iPhone**, not on a fixed day, because the work comes in
bursts.

Write the headline on the first line of the milestone's description, where
`just status` reads it; a milestone with no description says so. Whatever is
still open at the cut rolls to the next milestone. If the headline keeps
growing, cut anyway and rename the milestone.

**A build on a phone does not need a release.**
`gh workflow run release-testflight.yml --ref <branch>` puts a signed build on
TestFlight from any branch in about 15 minutes. It skips the Sentry release
step and takes the version in `ios/project.yml`, so its crashes arrive with no
release attached.

**A release's write-up is its GitHub release**, generated from the milestone.
The phase is in the roadmap's [Now](roadmap.md#the-ranking) section.
