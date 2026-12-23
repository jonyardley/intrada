---
name: intrada-shipping
description: The route from finished code to merge in intrada, in order (gates, review, draft, live check when a screen changes, CI, ready, after ready), with the PR and issue templates. Read before opening or updating any PR or writing an issue.
---

## The route

Every PR follows these steps in order, whatever order a brief gives (#2921).
Point at a step by its name, never its number, which goes stale when the
route changes. Models, review rounds, plan waits and the live check follow
`~/.claude/CLAUDE.md`; here only what is intrada's own.

1. **Gates**, run by the builder: `just pre-review`, plus `just ios-test`
   when `ios/` changed. Stop at the first failure. UI tests wait for Review.
2. **Review** before the push, because one left until after gets skipped
   (#1550), run by the builder, which fixes its own findings.
   `just review-route` decides: `reviewer` on code or tests, launched from
   the builder's worktree so it can run tests (#2960), briefed with that
   worktree's absolute path and the issue; `/code-review` inline on agent
   instructions; none on documentation only. When the route names bridge
   changes, the reviewer reads those first. A fix touching `ios/` reruns
   `just ios-test` and the UI classes it touches (#1884). A new or reshaped
   bridge type ships with a `LiveBridge` test (#846, #1953);
   `scripts/check-bridge-tests.sh` checks one names it (#2101), and the
   reviewer reads the assertion.
   **While the review reads the same commit**, run the UI tests closest to the
   change in one command, `just ios-test-ui-class <Class> <Class>` (#3268): at
   most four classes, first those the diff adds or edits, then those that drive
   a form it reshapes (#2993) or call a test helper it changes, found by
   grepping the helper's name under `ios/IntradaUITests` (#3146). None for a
   change only a snapshot can see. CI runs every class (#2114). Both must pass
   before the push.
3. **Out-of-scope findings** are fixed here, or listed under "Not fixed" in
   the review comment with one line of why. Only one with horizon now or next
   becomes an issue, through `just issue-open` and `just epic-add EPIC N`, run
   from a worktree, since the main checkout refuses them as scripts. The
   review comment ends `Deferred items tracked: #N` or `none`.
4. **Open** a draft with `just pr-open` once the branch is pushed (it
   refuses an unpushed branch), never a bare `gh pr create`, with the
   body below, written to the scratchpad with the Write tool and passed as
   text, `"$(cat <scratchpad>/body.md)"`; the review summary goes on verbatim
   as the first comment, naming the agent.
5. **Live check, only when a screen changes**: the `checker` agent runs once
   on the last commit against the story's checks (the plan's Done looks like
   lines), with screenshots. Its brief names the device route in
   `docs/ios-testing.md` (iOS 27, `SIM_WORKTREE=live`) by line, since the
   checker skipped it twice when told only to read its agent file (#3203).
   Those screenshots are the ones the owner gives a word on at Ready.
6. **CI**: in T3 Code, once the draft is open, the main session (never a
   builder subagent, which no wake reaches) calls `watch_pull_request` and
   ends the turn; T3 wakes it when checks, reviews or the merge state change.
   On a wake read the checks, reviews and mergeability with
   `pull_request_read`, and on a red check only the failed step's last lines
   with `ci_logs`. Reproduce a red UI test with `just ios-test-ui-class`.
   Compare Codecov's patch comment with the body's Coverage line; an
   unexpected gap gets a test or a PR comment. Then go on to Ready once every
   check is green; checks still running, or a fix just pushed, means end the
   turn again. A merged or closed wake: `unwatch_pull_request` and stop; After
   ready still runs on the owner's next message. Never poll or stream logs.
   T3's tools may be deferred: load them with ToolSearch first. Without them,
   stop at the open draft and read the same on the owner's next message.
7. **Ready**: `just pr-ready <pr> <issue>` refuses until the route is done. A
   screen change also waits for the owner's yes on its pictures.
8. **After ready**: stop; never wait on the merge. On the owner's next
   message read the PR state. Merged: write the handover for the next issue
   from the main checkout (`just handover N` reads the current branch), then
   `just worktree-done`. Closed unmerged: say so. Never ask the owner to say
   merged.

## Verifying a change on the simulator

Every feature ships in one PR, core commits first: a merged core with no
caller is shell-dead (#1374).
Drive a UI change on iPhone (`just ios-run`, then the runtime tools) and say
in What I checked what you drove and saw: a snapshot proves a frame renders,
not that a tap works. `needs-device` is only for what a simulator cannot do
(camera, haptics, some gestures, background audio, Live Activities), and
names what a person does by hand.

**Eyes before ready.** For app work the story's "When I ..., I see ..." checks
are the plan's Done looks like lines, and the checker's screenshots of them go
in the body. A screen change carries them beside iPhone before and after images
from `just pr-visuals`, run after the push since its URLs pin the pushed
commit (#1631), and the line "Waiting for the owner's word on the
screenshot", which becomes "Approved on YYYY-MM-DD" on a yes; a no is a push
to the open PR (#1891). A screen built from a picked option is set beside
the option's picture: the checker's brief names that picture, and the checker
lists every difference in position, spacing and wording before the owner sees
it; the plan's Done lines carry the option's numbers, a centre line or a gap
(#1000, #3102). A change
no snapshot shows has nothing for
`pr-visuals`: capture the screens with a throwaway UI test, and take the
"before" app code from `git merge-base origin/main HEAD`, since `origin/main`
moves under you when another session fetches (#2519).

## PR bodies and issues

Both are read cold, months later; the headings in
`.github/pull_request_template.md`, and `story.md` and `epic.md` under
`.github/ISSUE_TEMPLATE/`, are fixed. Every issue, harness and audit ones
included, uses one of the two.

- **Look at**: one line naming the decision or risk the owner should judge;
  on Tier 3 or a sensitive surface, each residual risk ending in its issue or
  "deliberate, not tracked", never spelling out an exploitable gap.
- **What this fixes**: what the affected person notices, in the first
  sentence, then one sentence on why this approach over the obvious other. No
  paths, symbols or code.
- **What I checked**: the evidence each check produced, the screen pictures
  included; "gates green" is one line with counts, and the check that could
  have failed earns the space. Coverage names the expected gaps (Tier 2 and
  up). Reviewer findings go in the review comment.

A Tier 1 or 2 body runs at most 350 words before the checklist; `just
pr-open` enforces it (`SKIP_BODY_CHECK=1` for a justified case). Checklist
lines that do not apply are deleted.

Stories: "As a musician, I want ..., so that ...", two to four checks written
"When I ..., I see ...", the size (about 400 added lines or less, one pull
request), where it lives. Epics: the goal and the order of stories. How goes in
the plan comment. A bug's first check is the steps, what was expected and what
happened, the build and the device; logs and measurements go last.

## Plan comment

The plan Jon approves in Plannotator is the plan. Its layout, and how to post
it on the issue, come from the global plannotate skill
(`~/.claude/skills/plannotate/SKILL.md`); post it before the first commit. The
repo is public, so the posted plan never spells out an exploitable gap, and a
picked option's picture is linked. While writing it, a term outside
the glossary (`docs/reference.md`) is said plainly or added; an internal name
carries the document it resolves in on first use. **Tier** means the ceremony
level the PR body's length cap and coverage line use; the test gates are "the
fast tier" and "the full tier". No tick marks, symbols or emoji, except the
harness's attribution footer.
