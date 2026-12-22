# Operational reference

Owner: Jon. Last checked against the code on 16 Dec 2026.

> The detail behind the rules in [`CLAUDE.md`](../CLAUDE.md), read on demand.
> Why each rule exists is in [`decisions.md`](decisions.md) or beside the rule.

## Commands

`just --list` prints every recipe with one line on what it does, grouped by
iOS and worktrees; the justfile is the one copy. Test tiers and
worktree simulator isolation are in [`ios-testing.md`](ios-testing.md); the
stamp is in the glossary below.

### Binding regeneration

Recipes regenerate the Swift bindings only when `intrada-core` or
`intrada-ffi` changed. `ios/generated/.gen-stamp` holds the core source hash
and the slices built: simulator recipes build one slice (#2181), `just ios` and
`ios-build-release` need all three, and `just ios-gen` forces them. A stale
stamp is the tell when iOS tests misbehave after a core type change.
Each regeneration writes to a staging folder and `scripts/sync-if-changed.sh`
copies only the files whose bytes changed, so a logic-only core edit leaves
the Swift bindings' dates alone and Xcode recompiles no Swift (#2732).

### Swift formatting

`just ios-fmt-check` runs the toolchain's `swift format` on the hand-written
trees, never `ios/generated`. So `git blame` skips the one-time reformat:

```bash
git config blame.ignoreRevsFile .git-blame-ignore-revs
```

### Logging

`just ios-logs` filters the unified log to `subsystem == "com.intrada.native"`.
`report(_:)` (`ios/Intrada/Core/Logging.swift`) logs swallowed FFI and bincode
bridge errors there, the silent no-op class (#846), which otherwise leaves no
trace wherever Sentry has no DSN: CI always, and dev unless `SENTRY_DSN_NATIVE`
is set.

### TestFlight

`just testflight` mirrors `.github/workflows/release-testflight.yml`; setup is
in [SETUP.md section 3](../SETUP.md#3-native-ios-to-testflight). A tagged run
bakes in `SENTRY_DSN_NATIVE` and creates the Sentry release; a missing DSN
secret fails it at its first step (#1553). It uploads the debug symbols too,
when the Sentry auth token is set (#1610).

### Git hooks

A `SessionStart` hook runs `scripts/install-git-hooks.sh` for Claude Code
sessions. The pre-push check catches a push onto a merged PR's branch, flags
comment bloat and runs the dash check. Manual install and first-time iOS setup
are in the [README](../README.md#prerequisites).

### Demo data vs real on-device data

A plain launch reads the on-device store. The five sample items are opt-in
through `--seed-sample-data`: the **Intrada (Seeded)** scheme, or `just ios-run`
by default (`SEED=0` for real data). Seed mode (`Event::LoadSampleData`) skips
store hydration, so never use it to test persistence.

### Hot reload

`just ios-hot` launches the seeded app from its own project (`ios/hot-reload.yml`);
saving a view then redraws it in place in about two seconds. A new stored property, file,
asset or changed function signature needs `just ios-hot` again, and a new view needs the
`@HotReload private var hotReload` line to redraw. A save that does not show is explained in
`ios/build/dd-hot/hot-reload.log`.

### CI tools

A CI job installs cargo tools through `.github/actions/install-tools`, never
`taiki-e/install-action` directly: the tools come from the Actions cache and
download from GitHub release pages only on a miss, so a release outage cannot
fail a job whose tools are already cached (#2778). Every tool takes a version, which the cache key names; a
version change or an install-action bump downloads once and caches again.
actionlint follows the same pattern in the Security job. Nothing bumps the pins
automatically; `just`, `cargo-nextest`, typos and cargo-shear also appear in
`mise.toml`.

## Knowledge graph (graphify)

The graph lives in the main checkout at `graphify-out/` (gitignored); from a
worktree, that is the parent of `git rev-parse --path-format=absolute
--git-common-dir`. Install with `uv tool install graphifyy` (two y's);
`.graphifyignore` sets the scope.

```bash
graphify query "<question>"   # from the main checkout root
graphify path A B             # trace how two concepts connect
graphify . --update           # refresh after a doc-heavy merge
```

Git hooks refresh the code graph; run `--update` by hand after doc-heavy
merges.

## Environment variables

### Native iOS (optional): Sentry

`SENTRY_DSN_NATIVE` in `.env` captures crash and error events from local dev
builds, tagged `environment=development`. The chain:

1. The justfile's `set dotenv-load` feeds the variable in.
2. `xcodegen` writes it to the `SENTRY_DSN` build setting.
3. The partial `ios/Intrada/Info.plist` carries `SENTRY_DSN = $(SENTRY_DSN)`,
   so the value lands in the built plist.

Step 3 matters because `INFOPLIST_KEY_*` carries only Apple's own keys;
without it Sentry silently never starts. It is unset in CI, and an empty value
is a safe no-op.

## Mutate-response variants, in full

A write mints a ulid in core, pushes the entry into the model and dispatches
the save; `PersistenceOutput::Ack` is a no-op, `Failed` surfaces `last_error`,
and nothing refetches. A finished practice is the exception: `SaveSession` parks it
until the store answers, so its `Ack` is the push and the recovery-copy clear,
and its `Failed` keeps the summary and raises the banner (#974).

## The comment density gate

The `pre-push` hook (`.githooks/`) flags a branch pushing too many comment lines
against code, exempting diffs under 25 added code lines. Bypass a justified
case with `SKIP_COMMENT_CHECK=1 git push`, or in CI with the
`comments-justified` label. The policy is in
`.claude/rules/code-and-tests.md`.

## How a rule leaves CLAUDE.md

`CLAUDE.md` loads into every session, so prune it continuously. A rule leaves
when:

1. **A gate replaced it**: its prose goes in the same change.
2. **The incident aged out**: "has this happened since?" No is a delete, yes is
   a gate.
3. **The surface went away**: it goes with the surface.

Silent-breach invariants never leave: the positional bridge, append-only
migrations, the device as the only copy of the data. Worthwhile reasons go to
`decisions.md`; never leave a rule marked obsolete.

## Glossary

Process words that recur in docs, issues and PR bodies. Feature names do not
belong here: they follow the plain-language rule (`docs/style-guide.md`).

- **slice**: the smallest independently shippable piece of a feature; each one
  ships and is used before the next is built.
- **stream**: one line of work in one worktree and session; *vertical* means
  core and shell together.
- **tier**: how much ceremony a change gets. Tier 1 is a small change off the
  sensitive surfaces that builds straight after its plan is shown (a bug fix,
  copy, a one-file change); anything on a silent-failure surface, a migration
  default for example, is at least tier 2. Tier 2 is a planned change; tier 3
  is a planned change that also needs a short spec (a net-new top-level
  feature, a non-additive bridge change, Crux core architecture, auth or
  schema); an additive bridge change keeps its tier.
- **fast tier / full tier**, the two iOS test gates: `just ios-test` (unit and
  snapshot) and `just ios-test-full` (adds XCUITests). CI runs the full tier on
  every PR; locally it is for debugging a UI failure (#2114). Not the ceremony
  tier above.
- **the lane**, the TestFlight release workflow
  (`.github/workflows/release-testflight.yml`); runs on a tag, or by hand.
- **the stamp**, the freshness fingerprint the iOS recipes write so an
  unchanged tree skips a stage; delete it to force every stage to run.
- **hero**, the large block at the top of the Practice tab, which holds the
  plan for the time you have.
- **worktree**: a separate git checkout so parallel streams do not collide.
- **bridge**: the generated FFI boundary (Event, Effect, ViewModel) between the
  Rust core and the shell. The library rows, session history and week strip
  cross inside `AppEffect`s sent only when they change, not the `ViewModel`
  (#1801).
- **local-first**: works offline against the on-device store; no HTTP on the
  path.
- **projection / derived**: computed from existing session history; no new
  stored data.
- **shell-dead**: core code no screen calls any more; a deletion candidate
  (#1374).
- **harness**, the machinery around the model: rules, skills, agents, hooks,
  settings, the recipes agents drive, and memory.
- **process**, the steps one unit of work takes: claim, isolate, route, plan,
  build, review, ship.
- **isolation**, worktrees and who may edit where
  ([`worktrees.md`](worktrees.md)).
- **routing**, which rung a piece of work runs on. A **rung** is one model and
  effort pair; the role table in `~/.claude/CLAUDE.md` picks it.
- **context**, what a session carries and for how long.
- **speed**, Jon's time from claiming an issue to its merged PR.
- **rework**, the fix PRs, reverts and corrections a piece of work needed.
- **spend**, tokens and dollars; the constraint rather than the goal.
