---
name: intrada-shipping
description: The route from finished code to merge in intrada, in order (retro when something went wrong, gates, review, draft, CI, ready, after ready), with the PR and issue templates. Read before opening or updating any PR or writing an issue.
---

## The route

Every PR follows these steps in order, whatever order a brief gives (#2921).
Point at a step by its name, never its number, which goes stale when the
route changes.
Each spawn names its model and effort from the role table in
`~/.claude/CLAUDE.md`; rounds, and who fixes findings, follow the global
review rule there.

1. **Retro, only when something went wrong** that no test or check caught,
   once the code is done and before the gates, so any lesson and its fix are
   checked, reviewed and built with the code (#2962): one lesson per miss,
   given an outcome (below), committed. First read the session's row in
   `just usage 1 --quality`, found by the first eight characters of the
   session id (the folder name in the scratchpad path), not by branch: a `cor`
   of two or more, a `peak` past 200k, or a model or effort that did not fit
   the work counts as something that went wrong, and its lesson names what to
   do differently. The row covers the whole session over the last day, so it
   is a rough signal; no row means the session was not among the costliest,
   and corrections are counted by hand. Judge the fit by the work, not only by
   the role table: when the table itself looks wrong, the lesson says which
   row and why. Anything is in scope for a lesson, the role table, global
   rules, guards and prompts included. Nothing went wrong, nothing is
   written; `just pr-ready` needs no lessons commit (#3034).
2. **Gates**, run by the builder: `just pre-review`, plus `just ios-test`
   when `ios/` changed, plus `just ios-test-ui-class <Class>` for each UI test
   class the diff adds or edits, and for each class that drives a form the
   diff reshapes (#2993), and for each UI test class that calls a test helper
   the diff changes, found by grepping the helper's name under
   `ios/IntradaUITests` (#3146); CI runs the full UI tier (#2114). Stop at the
   first failure. A mutation check is run by the builder too: mutate a line, run the tests, then restore it (#2519).
3. **Review** before the push, because one left until after gets skipped
   (#1550), run by the builder, which hands its findings back unfixed.
   `just review-route` decides: `reviewer` on code or tests, launched from
   the builder's worktree so it can run tests (#2960),
   briefed with that worktree's absolute path and the issue; a second
   `reviewer` paired from the core diff on a sensitive diff, and on auth, which
   is judged by hand; removing a field, not an enum variant, from a view type
   that is never saved, with only its readers, takes one `reviewer` on the
   whole diff and no live check unless a screen changes (#3049);
   `/code-review` inline on agent instructions, saying
   "comment-policy violations are Blockers"; none on documentation only. A fix
   touching `ios/` reruns `just ios-test` and the UI class it touched (#1884).
   Read a fix agent's diff before the re-review; its report is not the diff.
   A new or reshaped bridge type ships with a `LiveBridge` test (#846, #1953);
   `scripts/check-bridge-tests.sh` checks one names it (#2101), and the
   reviewer reads the assertion. The fixer then works in that same worktree,
   on the same branch; the worktree is removed once, after the merge.
4. **Out-of-scope findings** are fixed here, or listed under "Not fixed" in
   the review comment with one line of why. Only one with horizon now or next
   becomes an issue, through `just issue-open` and `just epic-add EPIC N`, run
   from a worktree, since the main checkout refuses them as scripts. The
   review comment ends `Deferred items tracked: #N` or `none`.
5. **Open** a draft with `just pr-open` once the branch is pushed (it
   refuses an unpushed branch), never a bare `gh pr create`, with the
   body below, written to the scratchpad with the Write tool and passed as
   text, `"$(cat <scratchpad>/body.md)"`; the review summary goes on verbatim
   as the first comment, naming the agent.
6. **Live check**: once the fixes are pushed, the `checker` agent runs once
   on the last commit against the story's checks (the plan's Done looks like
   lines), with screenshots where there is a screen. Those screenshots are
   the ones the owner gives a word on at Ready.
7. **CI**: stop once the draft is open; never wait on CI, in the background
   or otherwise. On the owner's next message read the checks and the PR's
   mergeability, and on a red check only the failed step's last lines.
   Reproduce a red UI test with `just ios-test-ui-class`. Compare Codecov's
   patch comment with the body's Coverage line; an unexpected gap gets a test
   or a PR comment. Then go on to Ready once every check is green; checks
   still running, or a fix just pushed, means say so and stop again.
8. **Ready**: `just pr-ready <pr> <issue>` refuses until the route is done. A
   screen change also waits for the owner's yes on its pictures.
9. **After ready**: stop; never wait on the merge. A lesson found after the
   retro (gates, review, CI or after ready) is posted on the PR as a comment when found,
   first line "Late lesson", so it survives a session that ends early
   (#2968). On the owner's next message read the PR state. Merged: write the
   handover for the next issue from the main checkout (`just handover N`
   reads the current branch), copying the PR's late lessons for the next
   retro, then `just worktree-done`. Closed unmerged: say so. Never ask the
   owner to say merged.

**Retro outcomes** (#2934). After checking for a repeat as the lessons header
says, each lesson gets one of two outcomes, and either one reshapes before it
adds: if a test or check already caught the mistake, nothing new is written;
otherwise sharpen, merge or remove an existing line before adding one, so the
rules stay short enough to be read. A lesson seen a second time (its
line reaches "(seen again 1)") always takes Issue, and that issue first
changes what the session saw when it went wrong (the message, refusal or
recipe output) so it names the right move; any doc line comes after (#2967):

- **Queued**: a prose change of about 30 lines or fewer to the doc, rule,
  skill, agent brief or command that would have prevented it. It waits for
  the weekly change (`/retro week`, due once 5 retro picks are queued and 30 pull requests have merged across all jonyardley repos, shown at session start in every project by the global setup, see
  [the guide](https://github.com/jonyardley/conductor/blob/main/docs/claude-code/weekly-change.md))
  and is not built now; the Process fixes line says "queued". The lesson stays
  under Lessons, so every session start still prints it, until the weekly
  change moves it to the archive with "fix:" and the file in front. A guard
  gap, a broken gate or red main is out of band and lands at once.
- **Issue** under the harness epic #1983: anything bigger, and any change to a
  script, recipe, hook, settings, CI workflow, `CLAUDE.md`, app code,
  frontmatter or a sensitive surface path. The lesson stays under Lessons
  ending "(issue #N)" while the issue is open. Its first check comes from
  rerunning the failing command or reading the saved output, not from memory,
  and Where it lives says when the file is machine-local, outside the repo:
  #2997 blamed a script that already read crashes, and #3021 a `/dev/null`
  refusal that never fired.

## Verifying a change on the simulator

Every feature ships in one PR, core commits first: a merged core with no
caller is shell-dead (#1374). On the sensitive surfaces `reviewer` reads the
core commits alone before the screens are added.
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
  "deliberate, not tracked", never spelling out an exploitable gap. Under it,
  **Process fixes**: each queued retro fix with its lesson, as "queued", or
  "none", the usual case; the weekly change adds the harness log row.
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

The plan Jon approves in Plannotator is the plan. Post it on the issue
unchanged, before the first commit; there is no separate form. A term outside
the glossary (`docs/reference.md`) is said plainly or added; an internal name
carries the document it resolves in on first use. **Tier** means the ceremony
level the PR body's length cap and coverage line use; the test gates are "the
fast tier" and "the full tier". No tick marks, symbols or emoji, except the
harness's attribution footer.
