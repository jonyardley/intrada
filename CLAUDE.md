# intrada Development Guidelines

<!-- Loads into every session: invariants, gotchas, commands, about 540 words. Everything
else lives in the path-scoped rules, the skills and the docs below. -->

intrada is a **practice notebook** for musicians: plan a session, play it, score it
(Plan, Practice, Track). One native shell, SwiftUI in `ios/`, on a Rust core. The Android
app was removed on 20 November 2026 (#2924); restore it from the tag `android-paused-2026-11-20`.
The web and Tauri shells were deleted (`docs/decisions.md`): **a request implying web work? Confirm the platform first.**
Direction: `docs/roadmap.md`; in flight: `just status`.

Where these instructions describe the code or its conventions and disagree with it, follow the code and tell me which doc is out of date. Where a design page states a rule that must hold, stop and ask.

## Commands

```bash
just check            # CI's Rust and hygiene jobs, bar MSRV and coverage; run before pushing
just pre-review       # check, plus ios-fmt-check when ios/ changed
just ios-run          # build + launch on simulator + screenshot (seeded; SEED=0 to persist)
just ios-test         # unit + snapshot; just ios-fmt-check for ios/
```

- **Drive iOS through the `just` recipes, never a bare `xcodebuild` or an MCP build, run or
  test call** (#1536, #1537); `RenderPreview` is the one exception. A passing run prints its
  counts; silence is never the evidence.
- **Read source with the Read tool, not `cat`**: path-scoped rules fire on Read.
- Mechanics: [`docs/reference.md`](docs/reference.md), [`docs/ios-testing.md`](docs/ios-testing.md).

## Architecture (non-negotiables)

```text
User → Events → crux_core (Rust) → Effects (Persistence, App, Render, Sync) → Shell → I/O
```

1. **Core owns all logic.** No business rules, validation, domain decisions or domain state
   in Swift, only UI interaction state; if tempted, it is an `Event` or `Command`
   in `intrada-core`.
2. **The shell is a dumb pipe.** It renders the `ViewModel` and fulfils effects: local data
   through the shared `intrada-store`, crash recovery through an `AppEffect`.
3. **Typed bindings, no hand-written FFI.** Never hand-edit `ios/generated/`; fix the
   Rust type and regenerate the bindings.

## Gotchas

- **JSON-only serde attrs break the bincode bridge silently** (#846); a stub-bridge test
  cannot catch it: use `LiveBridge`.
- **A field inside the crash-recovery snapshot invalidates every blob** (#1345): bump
  `ActiveSession::BLOB_VERSION` first, then re-pin; the shell's key follows it (#1116).

## Where the rest lives

- Code, comments and tests: `.claude/rules/code-and-tests.md`, loaded on `crates/` and `ios/`
  files; offline-first, UI, quality bars and silent-failure surfaces: the
  other `.claude/rules/`. They load when a session whose folder is the worktree
  opens a matching file with the Read tool, and usually for its helpers. A session in
  main reading a worktree's files gets none, no helper can count on them, and a shell
  read loads none: then read them by hand. Every rule binds either way.
- Review, model, effort and lane size: `~/.claude/CLAUDE.md`, "Subagents, review and lane
  size" and "Speed and reliability"; here only the local detail.
- Claim, worktree, plan, build and routing (unplanned work: discuss first):
  [`docs/working-with-agents.md`](docs/working-with-agents.md); epics:
  [`docs/how-the-work-runs.md`](docs/how-the-work-runs.md#epics).
- Decisions whose records were removed: [`docs/decisions.md`](docs/decisions.md).
- Shipping: `/intrada-ship` and the `intrada-shipping` skill; more than one session: the
  `intrada-parallel-streams` skill.
- Writing: British English, no dashes, plain language, in PR bodies, issues,
  comments and every technical or design document, checked or not ([`docs/style-guide.md`](docs/style-guide.md),
  [`docs/tone-of-voice.md`](docs/tone-of-voice.md)).
