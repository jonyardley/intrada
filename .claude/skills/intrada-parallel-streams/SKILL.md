---
name: intrada-parallel-streams
description: Running more than one Claude Code session or subagent against this repo at once: at most one stream in the Rust crates, the decoupled file set a second stream may use, the serialisation points never edited in parallel, one agent per vertical slice, worktree mechanics, and the definition of done. Read before starting a second stream or fanning out.
---

## Stream rules

`just claim` stops two streams building the same issue; these rules stop two
streams colliding in the same files.

- **At most one stream touches `crates/`** (#1839). How many streams run is the
  global planner skill's limit, never a number kept here (#3254); outside a
  planner, builds run one after another unless Jon asks. Each shell-only stream names the screens
  it owns before it starts. Editing runs concurrently, testing does not: test
  runs serialise on app launch whatever device they name (#1621;
  `docs/ios-testing.md`, "Running alongside another checkout (worktrees)").
- A **stream touching neither `crates/` nor `ios/`** keeps to the
  decoupled set: `docs/`, `specs/`, `design/`, or CI and tooling (`justfile`,
  `.github/workflows/`).
- **Core serialisation points**: `crates/intrada-core/src/app.rs`,
  `crates/intrada-core/src/domain/session/`, `Cargo.lock`. Serialise with any
  live branch touching one, and never pair anything with a dependency bump.
- **Shell serialisation points**, which govern every screen, so a stream
  touching one serialises with every other live stream:
  `ios/IntradaTests/SnapshotTestCase.swift`, the preview fixtures in
  `ios/Intrada/DesignSystem/` (`PreviewStores.swift`,
  `LibraryPreviewFixtures.swift`, `SessionPreviewFixtures.swift`),
  `ios/Intrada/DesignSystem/Theme.swift`, `ios/project.yml`. About half of
  shell-only pairs collide here, so check these files before assuming two are
  independent.
- **One worktree per session**: a T3 Code task folder is the session's, and so
  is a planner's builder's. It starts cold, so copy the generated files and
  Swift packages in first (`docs/worktrees.md`, "In T3 Code"). A builder lane
  outside T3 gets Claude Code's isolated worktree, named by absolute path in its
  brief. `just worktree-new <name>` (fresh `origin/main`, already warm, #2191)
  is for a session started in a terminal, then `cd <worktree> && claude`. After the PR merges, `just worktree-done`
  removes it once, when the PR is merged, the tree is clean and nothing is
  unpushed (`docs/working-with-agents.md`).
- **Once you have a worktree, edit only inside it.** A green run proves
  nothing about whose work is in the tree: read the diff before `git add`,
  and never `git add -A` on a shared checkout.
- **Clear a conflicting PR by merging main in, never rebasing**:
  `git fetch origin main && git merge origin/main && git push`.
- **Dependent PRs stack, depth 2 at most**, the child based on the parent's
  branch. After the parent squash-merges:
  `git rebase --onto origin/main <parent-old-head>`.

## One agent per slice

**A vertical slice is one agent's job.** Never split core and iOS across two
agents: the shell agent cannot see the core invariant it needs (#1223).

Fan out only for independent pieces: no shared contract in flight, nothing
blocked on another's output, such as a sweep across many files or unrelated
tasks in the decoupled set. One worktree per agent; the lead integrates and
runs `just check` and the suites once at the end; one agent runs iOS tests at
a time.

**Contract before code**, for one agent as much as several: pin the
Event, Effect and ViewModel shape before wiring either side.

## Definition of done, before requesting review

`/intrada-ship`, the `intrada-shipping` skill and the PR template checklist hold it.
