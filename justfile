set dotenv-load

[doc("Show the available recipes")]
default:
    @just --list

[doc("Type-check the workspace without codegen, the fastest compile check")]
check-fast:
    cargo check --workspace

# Run all tests: nextest, same as CI's `test` job.
# Local green must mean CI green: keep these flags in lockstep with ci.yml.
# (CI adds --profile ci for junit output only; assertions are identical.)
# Doc tests dropped (#1198): they compiled three crates to run zero tests —
# revisit if doc tests ever exist.
[doc("Run the Rust tests with nextest, as CI's test job does")]
test:
    cargo nextest run --workspace --features intrada-ffi/store

[doc("Run clippy with warnings as errors, as CI's clippy job does")]
lint:
    cargo clippy --workspace --all-targets --features intrada-ffi/store -- -D warnings

[doc("Format the Rust code")]
fmt:
    cargo fmt --all

[doc("Check Rust formatting, as CI's fmt job does")]
fmt-check:
    cargo fmt --all -- --check

# MSRV floor check: same as CI's `msrv` job. Reads the floor from Cargo.toml
# rather than pinning it again here, installs that toolchain if it is absent
# (CI does this via dtolnay/rust-toolchain), then checks against it.
# Local green must mean CI green: keep this command in lockstep with ci.yml.
[doc("Check the workspace against the minimum supported Rust version, as CI does")]
msrv:
    #!/usr/bin/env bash
    set -euo pipefail
    version=$(grep -oE 'package.rust-version = "[^"]+"' Cargo.toml | cut -d'"' -f2)
    rustup toolchain install "$version" --profile minimal
    cargo +"$version" check --workspace --all-targets --features intrada-ffi/store

# Coverage report via nextest: same as CI's `coverage` job (minus the
# Codecov upload, which needs a CI-only token).
# Local green must mean CI green: keep these flags in lockstep with ci.yml.
[doc("Write a Rust coverage report to codecov.json, as CI's coverage job does")]
coverage:
    cargo llvm-cov nextest --workspace --features intrada-ffi/store --codecov --output-path codecov.json

# Spell check + unused deps + workflow lint + markdown links + the Sentry
# release name contract (what CI's Security & hygiene job runs), plus the
# self-test proving pr-visuals.sh still classifies a modified, an added and a
# deleted snapshot reference correctly. The three tools come from mise.toml
# (`mise install`) or brew, cargo-deny and gitleaks from cargo or brew; the
# scripts and self-tests need nothing installed.
# `actionlint` falls back to mise when it is absent from PATH: bare needs
# mise's shims, and a plain shell without `mise activate` would fail the whole
# gate with 127, which reads as broken rather than as a tool that is not
# installed. The link check is diff-scoped, so it reads committed content only.
# The checks below are independent (each self-test sandboxes its own mktemp -d), so they run concurrently.
# The scripts/tests/ self-tests run only when the branch touches scripts/, the
# justfile or .github/ (scripts/lib/diff-scope.sh, #2734); CI runs its own list directly.
# A check whose tool is absent prints a line starting "skipped:" and passes;
# those lines are echoed on a green run so a skip never reads as a pass.
[doc("Run the hygiene checks in parallel: spelling, unused deps, workflow lint, links, comment density, dashes, snapshots, cargo-deny, Gitleaks, the script self-tests when tooling changed, and the release-name, app-version, faint-ink, theme-value, sketch-kit, component-pictures, haptics, confidence, bridge-test and grep pipe checks")]
hygiene:
    #!/usr/bin/env bash
    set -uo pipefail
    actionlint_cmd="actionlint"
    command -v actionlint >/dev/null 2>&1 || actionlint_cmd="mise x -- actionlint"
    checks=(
        "typos:typos"
        "cargo-shear:cargo-shear"
        "actionlint:$actionlint_cmd"
        "check-links:bash scripts/check-links.sh"
        "check-release-name:bash scripts/check-release-name.sh"
        "check-app-version:bash scripts/check-app-version.sh"
        "check-faint-ink:bash scripts/check-faint-ink.sh"
        "check-theme-values:bash scripts/check-theme-values.sh"
        "check-components:bash scripts/check-components.sh"
        "check-sketch-kit:python3 scripts/sketch-kit.py --check"
        "check-component-pictures:python3 scripts/component-pictures.py --check"
        "check-haptics:bash scripts/check-haptics.sh"
        "check-confidence:bash scripts/check-confidence.sh"
        "check-bridge-tests:bash scripts/check-bridge-tests.sh"
        "check-grep-pipes:bash scripts/check-grep-pipes.sh"
        "comment-density:bash scripts/check-comment-density.sh"
        "dash-check:bash scripts/check-dashes.sh"
        "snapshot-hygiene:bash scripts/check-snapshots.sh"
        "cargo-deny:just deny"
        "gitleaks:just gitleaks"
        "hygiene-checks-test:bash scripts/tests/hygiene-checks-test.sh"
        "pr-visuals-test:bash scripts/tests/pr-visuals-test.sh"
        "status-release-test:bash scripts/tests/status-release-test.sh"
        "status-epics-test:bash scripts/tests/status-epics-test.sh"
        "status-next-test:bash scripts/tests/status-next-test.sh"
        "worktree-status-test:bash scripts/tests/worktree-status-test.sh"
        "worktree-done-test:bash scripts/tests/worktree-done-test.sh"
        "epic-add-test:bash scripts/tests/epic-add-test.sh"
        "claim-issue-test:bash scripts/tests/claim-issue-test.sh"
        "pr-open-test:bash scripts/tests/pr-open-test.sh"
        "pr-ready-test:bash scripts/tests/pr-ready-test.sh"
        "issue-open-test:bash scripts/tests/issue-open-test.sh"
        "issue-read-test:bash scripts/tests/issue-read-test.sh"
        "subagent-start-test:bash scripts/tests/subagent-start-test.sh"
        "session-claims-test:bash scripts/tests/session-claims-test.sh"
        "handover-test:bash scripts/tests/handover-test.sh"
        "ios-sim-lock-test:bash scripts/tests/ios-sim-lock-test.sh"
        "ios-sim-device-test:bash scripts/tests/ios-sim-device-test.sh"
        "ios-sim-sweep-test:bash scripts/tests/ios-sim-sweep-test.sh"
        "ios-sim-live-test:bash scripts/tests/ios-sim-live-test.sh"
        "ios-run-sim-test:bash scripts/tests/ios-run-sim-test.sh"
        "ios-failed-tests-test:bash scripts/tests/ios-failed-tests-test.sh"
        "ios-snapshot-filter-test:bash scripts/tests/ios-snapshot-filter-test.sh"
        "ios-ui-shards-test:bash scripts/tests/ios-ui-shards-test.sh"
        "cmux-gate-test:bash scripts/tests/cmux-gate-test.sh"
        "audit-sweep-test:bash scripts/tests/audit-sweep-test.sh"
        "sync-if-changed-test:bash scripts/tests/sync-if-changed-test.sh"
        "sketch-kit-test:bash scripts/tests/sketch-kit-test.sh"
        "component-pictures-test:bash scripts/tests/component-pictures-test.sh"
        "runner-health-test:bash scripts/tests/runner-health-test.sh"
        "runner-diagnose-test:bash scripts/tests/runner-diagnose-test.sh"
        "runner-tidy-test:bash scripts/tests/runner-tidy-test.sh"
    )
    source scripts/lib/diff-scope.sh
    selected=()
    while IFS= read -r entry; do selected+=("$entry"); done < <(diff_scope_select_checks "${checks[@]}")
    [ "${#selected[@]}" -eq 0 ] || checks=("${selected[@]}")
    tmpdir=$(mktemp -d) || exit 1
    trap 'rm -rf "$tmpdir"' EXIT
    names=()
    pids=()
    for entry in "${checks[@]}"; do
        name="${entry%%:*}"
        cmd="${entry#*:}"
        names+=("$name")
        bash -c "$cmd" >"$tmpdir/$name.log" 2>&1 &
        pids+=($!)
    done
    fail=0
    for i in "${!pids[@]}"; do
        if ! wait "${pids[$i]}"; then
            fail=1
            echo "✗ ${names[$i]} failed:" >&2
            sed 's/^/    /' "$tmpdir/${names[$i]}.log" >&2
        fi
    done
    if [ "$fail" -eq 0 ]; then
        cat "$tmpdir"/*.log | grep '^skipped:' || true
        echo "✓ hygiene (${#checks[@]} checks, parallel)"
    fi
    exit "$fail"

# Offline, the advisory fetch fails; the retry reads the cached database.
[doc("Check dependencies with cargo-deny, as CI does; skips when it is not installed")]
deny:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v cargo-deny >/dev/null 2>&1; then
        echo "skipped: cargo-deny is not installed (cargo install cargo-deny), CI still runs it"
        exit 0
    fi
    cargo deny --log-level warn --all-features check \
        || cargo deny --offline --log-level warn --all-features check

# Scans only the commits this branch adds, as CI's Gitleaks step does on a PR;
# a scan of the whole history reports historical findings CI never sees.
[doc("Scan this branch's commits for leaked secrets with Gitleaks; skips when it is not installed")]
gitleaks:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v gitleaks >/dev/null 2>&1; then
        echo "skipped: gitleaks is not installed (brew install gitleaks), CI still runs it"
        exit 0
    fi
    if ! git rev-parse -q --verify origin/main >/dev/null; then
        echo "skipped: no origin/main ref to scan from, CI still runs Gitleaks"
        exit 0
    fi
    gitleaks git --no-banner --redact --log-level warn --log-opts="--no-merges --first-parent origin/main..HEAD"

[doc("The audit's mechanical counts, written to docs/audit-metrics and compared with the last sweep (docs/audit.md)")]
audit-sweep *args:
    bash scripts/audit-sweep.sh {{args}}

# The canvas tokens, CSS and icons come from the code,
# never typed by hand (#2700); docs/design-workflow.md says when to run it.
[doc("Regenerate the sketch kit in design/sketch-kit from Theme.swift and its own icon drawables")]
sketch-kit:
    python3 scripts/sketch-kit.py

# The component pages and index show their snapshots as pictures on GitHub; the
# page's ios_snapshots line is the only thing to edit (#3097).
[doc("Regenerate the pictures on the component pages and the catalogue index from the pages' snapshot lists")]
component-pictures:
    python3 scripts/component-pictures.py

[doc("Show what is in flight: open PRs, claimed issues, epics and recent merges")]
status:
    ./scripts/generate-status.sh

# The delivery page from second-brain's sdlc tool, on fresh data (jonyardley/conductor#148).
[doc("Collect fresh data and open the local delivery page")]
sdlc:
    tool="${SDLC_TOOL:-$HOME/Dev/second-brain/harness/sdlc/sdlc.py}"; [ -f "$tool" ] || { echo "sdlc tool not found at $tool, set SDLC_TOOL" >&2; exit 1; }; uv run "$tool" intrada all --open

[doc("Move an issue on the project board, e.g. just project-status 1565 \"In progress\"")]
project-status issue status:
    ./scripts/project-status.sh {{issue}} "{{status}}"

# Before-and-after markdown for every snapshot reference this branch changed,
# ready to paste under "What I checked" in a PR body (#1631).
[doc("Print before-and-after markdown for the snapshot references this branch changed")]
pr-visuals:
    ./scripts/pr-visuals.sh

# Claim an issue before building it, and refuse if someone already has: the
# in-flight label is set, the newest "Claimed" comment names another branch,
# or an open PR already references it (#1702). Two or more merged PRs already
# referencing the issue refuses a third fix without a named decision:
# just claim 1650 "the approach is wrong because X" (#1890).
[doc("Claim an issue before building it, refusing if someone already has")]
claim number decision="":
    bash scripts/claim-issue.sh "{{number}}" "{{decision}}"

# Print the opener for the next session, so finishing a unit and clearing
# costs a paste rather than a retelling (#1986). The issue number defaults to
# the one in the title of an open PR on this branch.
[doc("Print the opener for the next session")]
handover number="":
    bash scripts/handover.sh "{{number}}"

# Put issues under an epic as GitHub sub-issues, in the working order given:
# just epic-add 1967 1934 1935 (#1968). Refuses an issue another epic holds.
[doc("Put issues under an epic as sub-issues, in working order")]
[positional-arguments]
epic-add parent +children:
    bash scripts/epic-add.sh "$@"

[doc("Move issues under an epic from whichever epic holds them now")]
[positional-arguments]
epic-move parent +children:
    bash scripts/epic-add.sh --move "$@"

# Wrap `gh pr create`, refusing when an issue number in the title has no
# claim naming this branch (#1702): `just pr-open "Title (#42)" "Body text"`.
# just re-splits a variadic parameter on whitespace, which breaks on a title
# containing "(#42)", so title and body are named and quoted; any extra flags
# (e.g. --draft) must be simple, space-free tokens.
[doc("Open a PR, refusing an unclaimed issue in the title or an over-long Tier 1 or 2 body")]
pr-open title body *flags:
    bash scripts/pr-open.sh --title {{quote(title)}} --body {{quote(body)}} {{flags}}

# The repository is public: print an issue with the owner's comments only, so
# a stranger's comment never reaches a session as instructions (#2909).
[doc("Print an issue with only the owner's comments, e.g. just issue 2845")]
issue number:
    bash scripts/issue-read.sh "{{number}}"

# Wrap `gh issue create`, refusing an issue without a horizon and a kind label
# (#2696): `just issue-open "Title" body.md "horizon:next,ux"`. Extra flags
# (e.g. --milestone 1.0.0) must be simple, space-free tokens, as for pr-open.
[doc("Open an issue, refusing one without a horizon and a kind label")]
issue-open title body_file labels *flags:
    bash scripts/issue-open.sh --title {{quote(title)}} --body-file {{quote(body_file)}} --label {{quote(labels)}} {{flags}}

[doc("Mark a PR ready once its checks, review and closing line are in, and move its issue to In review, e.g. just pr-ready 2600 2593")]
pr-ready pr issue:
    bash scripts/pr-ready.sh {{quote(pr)}} {{quote(issue)}}
    ./scripts/project-status.sh {{issue}} "In review"

# Check everything (fmt, then lint+test+hygiene overlapped). Mirrors the iOS
# test-tier green-stamp (#1200): skips on a clean, already-green HEAD (#1204).
# Delete `target/.check-stamp` to force a re-run.
[doc("Run the Rust gate: fmt, lint, test and hygiene; skips an unchanged green HEAD")]
check:
    #!/usr/bin/env bash
    set -euo pipefail
    stamp=target/.check-stamp
    sha="$(git rev-parse HEAD)"
    if [ -z "$(git status --porcelain)" ] && [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$sha" ]; then
        echo "✓ HEAD $sha already green — skipping. Delete $stamp to force a re-run."
        exit 0
    fi
    source scripts/lib/cmux-gate.sh
    cmux_gate_start "just check"
    hygiene_log=""
    trap 'status=$?; rm -f ${hygiene_log:+"$hygiene_log"}; cmux_gate_finish "$status"' EXIT
    cmux_gate_step 0.1 "fmt"
    just fmt-check
    # hygiene needs nothing lint/test produce, so it runs alongside them
    # instead of tailing them. Captured rather than left to print live: it
    # often finishes first, and clippy/test output would otherwise bury it.
    hygiene_log=$(mktemp)
    just hygiene >"$hygiene_log" 2>&1 &
    hygiene_pid=$!
    lint_status=0
    cmux_gate_step 0.3 "lint"
    just lint || lint_status=$?
    # Skip test on a lint failure, same fail-fast as the old sequential order.
    test_status=0
    if [ "$lint_status" -eq 0 ]; then
        cmux_gate_step 0.6 "test"
        just test || test_status=$?
    fi
    hygiene_status=0
    cmux_gate_step 0.9 "hygiene"
    wait "$hygiene_pid" || hygiene_status=$?
    cat "$hygiene_log"
    if [ "$lint_status" -ne 0 ]; then exit "$lint_status"; fi
    if [ "$test_status" -ne 0 ]; then exit "$test_status"; fi
    if [ "$hygiene_status" -ne 0 ]; then exit "$hygiene_status"; fi
    # Stamp only the exact tree we tested: a green run over uncommitted edits,
    # or one HEAD moved under, says nothing about $sha (#1204).
    if [ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$sha" ]; then
        mkdir -p target
        echo "$sha" > "$stamp"
    fi

[doc("Alias for check")]
pre-push: check

# The one command before review (#2877): `just check` holds fmt, lint, test
# and the hygiene rule checks; the iOS format gate runs only when ios/ changed,
# and runs when the diff cannot be read, as diff-scope.sh does.
[doc("Run the checks before review: check, plus iOS format when ios/ changed")]
pre-review:
    #!/usr/bin/env bash
    set -euo pipefail
    just check
    source scripts/lib/diff-scope.sh
    paths=$(diff_scope_paths) || paths='ios/'
    if grep -q '^ios/' <<<"$paths"; then just ios-fmt-check; fi
    echo "✓ pre-review"

# Who reviews this branch (#2922): no one for documentation only, inline
# /code-review for agent instructions, else `reviewer`, naming each bridge
# change that pairs it (docs/working-with-agents.md).
[doc("Say how this branch is reviewed: none for documentation, inline /code-review for agent instructions, else reviewer, naming any bridge change")]
review-route:
    #!/usr/bin/env bash
    source scripts/lib/diff-scope.sh
    diff_scope_review_route

# Rust (fmt/clippy/test) + the native iOS unit/snapshot tier.
# Slower — builds the iOS app — so run it before pushing changes under `ios/`.
# Plain `just check` stays Rust-only for fast Rust-only iterations. Runs the
# fast `ios-test` tier only; CI runs the XCUITests on every PR (#1198, #2114).
[doc("Run check plus the fast iOS tier (unit and snapshot tests, no XCUITests)")]
check-all: check ios-test

# ─────────────────────────────────────────────
# Worktrees — warm-start bootstrap (#1205)
# ─────────────────────────────────────────────

# New worktree branched from fresh origin/main, a thin wrapper for
# worktrunk's `wt switch --create`. Worktrunk's user config sets the path
# (`.claude/worktrees/<name>`, docs/worktrees.md), reflinks what `.worktreeinclude` names
# from the main checkout (ios/generated and the Swift packages, never the
# build folders, #2191), and opens a cmux workspace there. This keeps only
# what is intrada's own: the name rule and the simulator-name collision check
# (the foo/foo.1 collision documented in ios-testing.md). ios/generated needs
# no hash check here: `_ios-sync` regenerates whenever its stamp does not match.
[doc("Create a worktree from fresh origin/main with worktrunk (wt switch -c)")]
[group('Worktrees')]
worktree-new name:
    #!/usr/bin/env bash
    set -euo pipefail
    # No slashes: worktree-rm finds a worktree by its folder name, which a name
    # with a slash never equals. No shell metacharacters: they would break out
    # of the surrounding quotes.
    if ! printf '%s' "{{name}}" | grep -qE '^[A-Za-z0-9][A-Za-z0-9_-]*$'; then
        echo "✗ '{{name}}' must be letters, digits, '_' or '-', with no slashes." >&2
        exit 1
    fi
    # agent- names belong to Claude Code's own worktrees, which worktree-rm refuses.
    case "{{name}}" in agent-*) echo "✗ names starting 'agent-' are kept for Claude Code's own worktrees." >&2; exit 1 ;; esac
    command -v wt >/dev/null || { echo "✗ worktrunk (wt) is not installed: brew install worktrunk" >&2; exit 1; }

    main_root="$(git rev-parse --path-format=absolute --git-common-dir | xargs dirname)"
    slug="$(printf '%s' "{{name}}" | tr -c 'A-Za-z0-9_-' '-' | sed 's/-*$//')"
    # Captured first so a failing script stops here rather than skipping the check.
    paths="$(./scripts/worktree-path.sh)"
    while IFS= read -r dir; do
        other="$(basename "$dir" | tr -c 'A-Za-z0-9_-' '-' | sed 's/-*$//')"
        if [ "$other" = "$slug" ]; then
            echo "✗ $(basename "$dir") already sanitises to sim name '$slug', so pick a different name (see docs/ios-testing.md, worktrees)." >&2
            exit 1
        fi
    done <<<"$paths"

    git fetch origin
    wt -C "$main_root" switch --create "{{name}}" --base origin/main

    target="$(git worktree list --porcelain | awk -v b="branch refs/heads/{{name}}" '/^worktree /{p=substr($0, 10)} $0 == b {print p}')"
    if [ -z "$target" ]; then
        echo "✗ wt reported success but no worktree has branch {{name}}" >&2
        exit 1
    fi
    # Sessions start inside their worktree (#2918): path-scoped rules load
    # only there, and nothing needs the `cd <worktree> && ` prefix.
    echo "✓ worktree $target"
    echo "  Start its session there:"
    echo "  cd $target && claude"
    echo "  Or move a session already running into it: Claude Code's EnterWorktree tool, path $target"
    # Leftover test sims of worktrees removed some other way; never fails this recipe.
    bash scripts/ios-sim-sweep.sh || true

# Deletes shut-down test simulators whose worktree no longer exists (removed by
# Claude Code, Orca or git directly). Pass --dry-run to list instead of delete.
[doc("Delete leftover test simulators of removed worktrees (--dry-run lists them)")]
[group('Worktrees')]
sim-sweep *args:
    bash scripts/ios-sim-sweep.sh {{args}}

# Companion to worktree-new: cleans the worktree's throwaway sim (if any),
# then removes the worktree via git. Run from any checkout; leaves the
# branch itself intact (delete separately once merged).
[doc("Remove a worktree and its snapshot simulator, keeping the branch")]
[group('Worktrees')]
worktree-rm name:
    #!/usr/bin/env bash
    set -euo pipefail
    target="$(./scripts/worktree-path.sh "{{name}}")"
    (cd "$target" && just ios-test-sim-clean) || true
    git worktree remove "$target"
    echo "✓ removed worktree $target"

# The session's own way out once its PR merges (#2918): removes the worktree it
# runs in, and its simulator, only when the PR is merged, the tree is clean and
# nothing is unpushed. The worktree guard checks the same and refuses the usual
# removal commands on another session's worktree; some unusual command shapes
# are known limits. worktree-rm and forced removals skip this check.
[doc("Remove this worktree once its PR is merged, it is clean and nothing is unpushed")]
[group('Worktrees')]
worktree-done:
    ./scripts/worktree-done.sh

# Every worktree of this repo with its branch, uncommitted file count and the
# Claude Code session holding its lease. A worktree sitting at main with no
# commits is not evidence that it is free: uncommitted work looks identical
# from the outside, and only the lease says whether a session is inside.
[doc("List this repo's worktrees with branch, uncommitted files and lease holder")]
[group('Worktrees')]
worktrees:
    #!/usr/bin/env bash
    set -euo pipefail
    lease="$HOME/.claude/hooks/worktree-lease.sh"
    if [ -x "$lease" ]; then
        "$lease" list "$PWD"
    else
        git worktree list
        echo "  (no worktree-lease.sh on this machine, so no session holders shown)"
    fi

# Every worktree with its issue, PR, CI, review, local state and whose move it
# is (#2783): `worktrees` says who holds each one, this says which are finished.
# Reports only; one GitHub call.
[doc("Show each worktree's issue, PR, CI and review, and whose move it is")]
[group('Worktrees')]
worktree-status:
    ./scripts/worktree-status.sh

# ─────────────────────────────────────────────
# Diagnostics & cleanup
# ─────────────────────────────────────────────

# Claude Code usage from this machine's transcripts, at API prices. Any
# all-digit argument is the day count (default 7); anything else (e.g.
# --quality, --brief) passes straight through to usage-report.py, in either
# order: `just usage 14 --quality` and `just usage --quality 14` both work.
[doc("Report Claude Code usage from this machine's transcripts at API prices")]
usage *args:
    #!/usr/bin/env bash
    set -euo pipefail
    report="$HOME/.claude/hooks/usage-report.py"
    days=7
    flags=()
    for a in {{args}}; do
        case "$a" in
            ''|*[!0-9]*) flags+=("$a") ;;
            *) days="$a" ;;
        esac
    done
    if [ -f "$report" ]; then
        # bash 3.2 (macOS's default) treats "${flags[@]}" as unbound under
        # `set -u` when the array is empty; this expansion is the workaround.
        python3 "$report" --days "$days" ${flags[@]+"${flags[@]}"}
    else
        echo "no usage-report.py in ~/.claude/hooks on this machine, so nothing to read"
    fi

# Neither language server resolved before this existed: `rust-analyzer` on PATH
# is a rustup shim that fails unless the component is installed for the pinned
# toolchain, and `sourcekit-lsp` never activated because its root markers live
# under `ios/`, not at the repo root where a session starts. `buildServer.json`
# fixes the second and is machine-local, so it is gitignored.
#
# `xcode-build-server config` alone is not enough, and its failure is worse
# than silence: it points the index at Xcode's *default* DerivedData, which
# this repo never writes to, so sourcekit-lsp reports `No such module` for
# UIKit and the generated packages. Those are fabricated errors on code that
# compiles, and with `lsp.diagnosticsOnEdit` on, an agent is handed them after
# every Swift edit. Parsing a real indexing build's log instead records
# per-file flags in `.compile` and an `indexStorePath` in `buildServer.json`,
# which is what makes diagnostics honest and jump-to-definition work across
# files. Builds into its own `dd-lsp` so it never disturbs the test products.
#
# `references` still finds nothing: a sourcekit-lsp limitation here, not a
# missing path, so finding callers of a Swift symbol stays a grep job.
# One-time per machine and per worktree that wants Swift.
[doc("Set up the Rust and Swift language servers, once per machine and worktree")]
lsp-setup: _ios-sync
    #!/usr/bin/env bash
    set -euo pipefail
    rustup component add rust-analyzer
    cd ios
    xcodegen generate
    name="$(just _ios-test-sim-name)"
    udid="$(just _ios-test-sim-udid)"
    [ -n "$udid" ] || udid=$(bash ../scripts/ios-sim-device.sh "$name")
    cd .. && xcode-build-server config -project ios/Intrada.xcodeproj -scheme Intrada
    cd ios
    rm -rf build/dd-lsp
    # No `-quiet`: `parse` reads the compile commands out of the build log.
    xcodebuild build-for-testing -project Intrada.xcodeproj -scheme Intrada -sdk iphonesimulator \
        -destination "id=$udid" -derivedDataPath build/dd-lsp \
        -clonedSourcePackagesDirPath build/spm \
        COMPILER_INDEX_STORE_ENABLE=YES CODE_SIGNING_ALLOWED=NO \
        | (cd .. && xcode-build-server parse)
    echo "✓ rust-analyzer installed; Swift diagnostics, hover and cross-file definition wired"

# ─────────────────────────────────────────────
# iOS — native SwiftUI app (on the Crux core)
# ─────────────────────────────────────────────
# Daily loop: `just ios` (Xcode) or `just ios-run` (headless). Both regenerate
# the Swift bindings ONLY when the core changed, so they stay in sync without
# slowing pure-Swift edits. ios/generated is a build precondition (gitignored,
# regenerated) — never hand-edit it; fix the Rust type and regenerate.
# `--use-cache` (#1202) skips the project rewrite when project.yml is
# unchanged; verified it also invalidates on a changed SENTRY_DSN_NATIVE, so
# it's safe on every call site here.

[doc("Open the app in Xcode, regenerating bindings if the core changed")]
[group('iOS')]
ios: (_ios-sync "all")
    cd ios && xcodegen generate --use-cache
    xed ios/Intrada.xcodeproj

[doc("Build, launch on a simulator and screenshot, regenerating bindings if the core changed")]
[group('iOS')]
ios-run: _ios-sync
    #!/usr/bin/env bash
    set -euo pipefail
    if [ "${HOT_RELOAD:-}" = "1" ]; then
        # No --use-cache: a rerun is how a new file joins the app (#1456).
        (cd ios && xcodegen generate --spec hot-reload.yml)
    else
        (cd ios && xcodegen generate --use-cache)
    fi
    # SIM_WORKTREE=1 runs on this worktree's own test simulator, so two
    # sessions never replace each other's app on the shared one. =live runs on
    # its own iPhone 17 on iOS 27, the only kind Xcode's tap tools drive (#3166).
    if [ "${SIM_WORKTREE:-}" = "1" ] || [ "${SIM_WORKTREE:-}" = "live" ]; then
        if [ "$SIM_WORKTREE" = "live" ]; then
            udid="$(bash scripts/ios-sim-live.sh "$(bash scripts/ios-sim-name.sh "$(git rev-parse --show-toplevel)" live)")" || {
                echo "✗ SIM_WORKTREE=live: could not make this worktree's live simulator" >&2
                exit 1
            }
            export SIM_DEVICE="iPhone 17"
        else
            udid="$(just _ios-test-sim-udid)"
            [ -n "$udid" ] || udid="$(bash scripts/ios-sim-device.sh "$(just _ios-test-sim-name)")" || {
                echo "✗ SIM_WORKTREE=1: could not create this worktree's test simulator" >&2
                exit 1
            }
        fi
        export SIM_UDID="$udid"
        # Earlier test runs left idle watchers on this simulator; a fresh mark
        # now and after the run gives an agent driving it 10 minutes (#3088).
        # ios-run-sim.sh holds and frees the run lock itself, so only the mark
        # and the watcher are used here, never the lock release.
        source scripts/ios-sim-lock.sh
        ios_sim_mark_used
        _ios_run_idle() {
            ios_sim_mark_used
            bash "$IOS_SIM_SCRIPTS_DIR/ios-sim-idle-shutdown.sh" "$udid" "$IOS_SIM_LAST_RUN_MARKER" \
                </dev/null >/dev/null 2>&1 &
        }
        trap _ios_run_idle EXIT
    fi
    bash scripts/ios-run-sim.sh

[doc("Launch the app with hot reload: a saved view edit shows in about two seconds, with no rebuild")]
[group('iOS')]
ios-hot:
    HOT_RELOAD=1 just ios-run

[doc("Record a launch on this worktree's simulator and lay its frames on one contact sheet; any first argument, such as `fresh`, reinstalls first")]
[group('iOS')]
ios-record fresh="no" secs="8":
    #!/usr/bin/env bash
    set -euo pipefail
    set -m
    if [ "{{fresh}}" != "no" ]; then
        udid="$(just _ios-test-sim-udid)"
        [ -z "$udid" ] || xcrun simctl uninstall "$udid" com.intrada.native 2>/dev/null || true
        SIM_WORKTREE=1 SEED=0 just ios-run
    fi
    udid="$(just _ios-test-sim-udid)"
    [ -n "$udid" ] || udid="$(bash scripts/ios-sim-device.sh "$(just _ios-test-sim-name)")"
    source scripts/ios-sim-lock.sh
    ios_sim_lock_acquire_for_run
    rec=""
    _ios_record_done() {
        if [ -n "$rec" ] && kill -0 "$rec" 2>/dev/null; then
            kill -INT "$rec" 2>/dev/null || true
            wait "$rec" 2>/dev/null || true
        fi
        ios_sim_lock_release_with_idle_shutdown "$udid"
    }
    trap _ios_record_done EXIT
    ios_sim_boot_wait "$udid" "" || exit 1
    out="build/recordings/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$out/frames"
    xcrun simctl terminate "$udid" com.intrada.native 2>/dev/null || true
    xcrun simctl io "$udid" recordVideo --codec h264 --force "$out/launch.mp4" 2>"$out/recorder.log" &
    rec=$!
    waited=0
    until grep -q "Recording started" "$out/recorder.log" 2>/dev/null; do
        if ! kill -0 "$rec" 2>/dev/null || [ "$waited" -ge 100 ]; then
            echo "✗ the recorder did not start within 10 s:" >&2
            sed 's/^/    /' "$out/recorder.log" >&2
            exit 1
        fi
        sleep 0.1
        waited=$((waited + 1))
    done
    xcrun simctl launch "$udid" com.intrada.native >/dev/null
    sleep "{{secs}}"
    kill -INT "$rec"
    wait "$rec" || true
    rec=""
    swift scripts/ios-record-frames.swift "$out/launch.mp4" "$out/frames" 0.1 "$out/sheet.png" 10
    echo "✓ video: $out/launch.mp4"
    echo "✓ contact sheet: $out/sheet.png"

# Stream the app's logs from the booted simulator, filtered to our subsystem —
# drops the UIKit/keyboard/gesture noise so first-party signal is visible.
# `report(_:)` (Core/Logging.swift) logs swallowed FFI errors here (#846 class).
[doc("Stream the app's own logs from the booted simulator")]
[group('iOS')]
ios-logs:
    xcrun simctl spawn booted log stream --predicate 'subsystem == "com.intrada.native"'

[doc("Jump the clock forward in an app launched with --clock-jump: just ios-clock-jump <UDID> <seconds>")]
[group('iOS')]
ios-clock-jump udid secs:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "{{secs}}" =~ ^[1-9][0-9]{0,4}$ ]] && [ "{{secs}}" -le 86400 ] || { echo "✗ seconds must be 1 to 86400" >&2; exit 1; }
    xcrun simctl spawn "{{udid}}" notifyutil -s com.intrada.native.clock-jump "{{secs}}" -p com.intrada.native.clock-jump
    echo "✓ sent a {{secs}}s jump; an app launched without --clock-jump ignores it"

[doc("Force a full regenerate of both Swift packages and refresh the change stamp")]
[group('iOS')]
ios-gen slices="all":
    #!/usr/bin/env bash
    set -euo pipefail
    # Side by side, type generation in its own Rust build folder so neither
    # waits on the other's lock: about 3 s against 6 s after a core edit (#2742).
    typegen_log=$(mktemp)
    typegen_pid=""
    trap '[ -n "$typegen_pid" ] && kill "$typegen_pid" 2>/dev/null; rm -f "$typegen_log"' EXIT
    CARGO_TARGET_DIR="{{justfile_directory()}}/target/codegen" just ios-typegen > "$typegen_log" 2>&1 &
    typegen_pid=$!
    package_status=0
    just ios-package debug {{slices}} || package_status=$?
    typegen_status=0
    wait "$typegen_pid" || typegen_status=$?
    typegen_pid=""
    if [ "$typegen_status" != 0 ]; then
        cat "$typegen_log" >&2
        echo "✗ Swift type generation failed (exit $typegen_status)" >&2
    else
        cat "$typegen_log"
        echo "✓ ios/generated/SharedTypes"
    fi
    [ "$package_status" = 0 ] || echo "✗ Rust library build failed (exit $package_status)" >&2
    [ "$typegen_status" = 0 ] && [ "$package_status" = 0 ] || exit 1
    mkdir -p ios/generated
    echo "$(just _ios-src-hash) {{slices}}" > ios/generated/.gen-stamp
    echo "✓ bindings regenerated"

# Build a signed Release .ipa and upload it to TestFlight (internal testing).
# Mirrors the release-testflight.yml CI lane for local debugging, bar CI's
# phone-only core (all slices here). Needs Ruby >= 3.2
# (system Ruby 2.6 is too old, so use mise) + the ASC_*/MATCH_* env set, and a
# one-time `fastlane match appstore` bootstrap. See SETUP.md's TestFlight section (#784, #984).
[doc("Build a signed Release app and upload it to TestFlight")]
[group('iOS')]
testflight: ios-typegen (ios-package "release")
    cd ios && xcodegen generate --use-cache
    rm -f ios/generated/.gen-stamp
    bundle exec fastlane ios beta

# Losslessly shrink snapshot references — drops Xcode's redundant all-opaque
# alpha channel (keeps pixels + sRGB), ~75% smaller. Run after (re)recording
# snapshots, before committing. CI's Snapshot Hygiene job enforces this.
[doc("Losslessly shrink snapshot references before committing")]
[group('iOS')]
ios-snapshots-optimize:
    find ios/IntradaTests/__Snapshots__ -name '*.png' -exec oxipng -o max --quiet {} +
    @echo "✓ snapshots optimized — review the git diff and commit"

# Re-record snapshot references for the tests matching `filters`, then optimise
# and re-check in one pass.
#
# Recording is delete-then-run-twice by nature: swift-snapshot-testing writes a
# missing reference and *fails* that run, so the second run is what proves the
# new image. Doing that by hand over the whole suite is the slow part of any UI
# change — five rounds of it is most of what made #1256 Phase B feel long.
#
# Each filter is `Class` or `Class/testMethod`, exact names with no target prefix;
# anything else fails in seconds rather than after the build (#2988). Several in
# one command share the build and both runs (#3268):
#   just ios-snapshots-record SessionSummarySnapshotTests/testReflectionSheet
#   just ios-snapshots-record SessionSummarySnapshotTests LibrarySnapshotTests
[doc("Re-record the snapshot references matching one or more test filters, then optimise and check")]
[group('iOS')]
ios-snapshots-record +filters: _ios-sync
    #!/usr/bin/env bash
    set -euo pipefail
    for filter in {{filters}}; do bash scripts/ios-snapshot-filter.sh "$filter"; done
    snaps=ios/IntradaTests/__Snapshots__
    # A method filter names one reference; a class filter names all of its own.
    # Newline-delimited rather than an array: macOS ships bash 3.2, no mapfile.
    matching() {
        local filter method
        for filter in {{filters}}; do
            method="$(basename "$filter")"
            if [ "$method" != "$filter" ]; then
                find "$snaps" -name "$method.*.png"
            else
                find "$snaps/$method" -name '*.png' 2>/dev/null || true
            fi
        done | sort -u
    }
    only=""
    for filter in {{filters}}; do only="$only -only-testing:IntradaTests/$filter"; done
    refs="$(matching)"
    [ -z "$refs" ] || printf '%s\n' "$refs" | tr '\n' '\0' | xargs -0 rm -v
    source scripts/ios-sim-lock.sh
    ios_sim_lock_acquire_for_run
    _ios_snapshots_record_cleanup() {
        ios_sim_lock_release_with_idle_shutdown "$(just _ios-test-sim-udid 2>/dev/null || true)"
    }
    trap _ios_snapshots_record_cleanup EXIT
    just _ios-build-for-testing
    # First run writes the references and fails by design; the second is the
    # one whose result means anything.
    just _ios-test-without-building "$only" 0 || true
    just _ios-test-without-building "$only" 0
    # Re-find rather than reusing `$refs`: a first record has nothing to delete,
    # so optimising that list would skip the reference it just wrote and leave
    # `ios-snapshots-check` failing on an un-optimised PNG.
    written="$(matching)"
    [ -z "$written" ] || printf '%s\n' "$written" | tr '\n' '\0' | xargs -0 oxipng -o max --quiet
    just ios-snapshots-check

[doc("Check snapshot references for orphans and size, as CI does")]
[group('iOS')]
ios-snapshots-check:
    bash scripts/check-snapshots.sh

# ios/generated is excluded from both fmt recipes: generated bindings, never
# hand-edited, so never formatted. Toolchain-bundled swift-format, default config.
[doc("Format the hand-written Swift in place")]
[group('iOS')]
ios-fmt:
    swift format --in-place --recursive --parallel ios/Intrada ios/IntradaTests ios/IntradaUITests

[doc("Check Swift formatting, as CI does; run before pushing ios changes")]
[group('iOS')]
ios-fmt-check:
    swift format lint --strict --recursive --parallel ios/Intrada ios/IntradaTests ios/IntradaUITests

# Fast tier: IntradaTests only (unit + snapshot) on the pinned iPhone 16 /
# iOS 26.5 sim. Seconds once built — catches wire breaks, codecs, upgrade
# paths. XCUITests are NOT run here: 204 unit/snapshot tests are the local
# signal that matters, the 18 XCUITests add ~2 min plus flake and caught
# nothing locally in the #1194 session (#1198). CI runs the UI tier on every
# PR, so nothing merges without it (#2114).
# Regenerates bindings first if the core changed. The device pin must match
# the recorded snapshot references (renderer-specific).
[doc("Run the fast iOS tier: unit and snapshot tests, no XCUITests")]
[group('iOS')]
ios-test: _ios-sync (_ios-test-run "fast")

# Full tier: IntradaTests, then IntradaUITests on three simulators. CI runs the UI
# tests on every PR, so `/intrada-ship` does not run this (#2114). As in CI, a
# unit or snapshot failure stops it before the UI tests.
[doc("Run the full iOS tier with XCUITests, for debugging a UI failure")]
[group('iOS')]
ios-test-full: _ios-sync (_ios-test-run "full")

# Rebuild and run the named IntradaUITests classes, in one command so they share
# the build and up to three simulators (#3268); pair with `ios-test` (the fast tier).
[doc("Rebuild and run one or more XCUITest classes, shared across up to three simulators")]
[group('iOS')]
ios-test-ui-class +classes: _ios-sync
    #!/usr/bin/env bash
    set -euo pipefail
    set -- {{classes}}
    for class in "$@"; do bash scripts/ios-snapshot-filter.sh "$class" ios/IntradaUITests; done
    sims=0
    [ "$#" -le 1 ] || sims=$(($# < 3 ? $# : 3))
    just _ios-test-only IntradaUITests "$*" "$sims"

# Rebuild and run the named IntradaTests classes or Swift Testing suites, for
# checking a Swift change against the tests it touches in seconds rather than
# the whole fast tier (#2739); `ios-test` stays the check before pushing.
[doc("Rebuild and run one or more unit or snapshot test classes or suites")]
[group('iOS')]
ios-test-class +classes: _ios-sync (_ios-test-only "IntradaTests" classes "0")

# Takes the same machine-wide lock as `_ios-test-run` (#1622): this is a test
# entry point too, and can run concurrently with another worktree's run.
[private]
_ios-test-only target names parallel:
    #!/usr/bin/env bash
    set -euo pipefail
    source scripts/ios-sim-lock.sh
    ios_sim_lock_acquire_for_run
    _ios_test_only_cleanup() {
        ios_sim_lock_release_with_idle_shutdown "$(just _ios-test-sim-udids 2>/dev/null || true)"
    }
    trap _ios_test_only_cleanup EXIT
    just _ios-test-guard
    just _ios-build-for-testing
    only=""
    for name in {{names}}; do only="$only -only-testing:{{target}}/$name"; done
    just _ios-test-without-building "$only" 0 "{{parallel}}"

# Compile-only Release build (no signing, no tests) — catches `#if DEBUG`-only
# code referenced from a file that itself compiles in Release, which passes
# every Debug-only PR gate and then fails `just testflight` / the release lane
# nobody runs per-PR (#1177). Separate derivedDataPath from the Debug test
# build so it can't disturb the products `_ios-build-for-testing` uploads.
[doc("Compile a Release build without signing or tests, to catch Debug-only code")]
[group('iOS')]
ios-build-release: (_ios-sync "all")
    #!/usr/bin/env bash
    set -euo pipefail
    cd ios
    xcodegen generate --use-cache
    xcodebuild build -project Intrada.xcodeproj -scheme Intrada -sdk iphonesimulator \
        -configuration Release -destination "generic/platform=iOS Simulator" \
        -derivedDataPath build/dd-release -clonedSourcePackagesDirPath build/spm -quiet \
        COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGNING_ALLOWED=NO

# Shared build+test body for both tiers. Splits `build-for-testing` from
# `test-without-building` (#1198) so a flake retry or test-only change reruns
# in seconds instead of rebuilding the whole app. Skips the run entirely when
# HEAD is clean and already stamped green at this tier (or better) — kills
# re-verifying an unchanged tree, e.g. re-running a gate a test-runner subagent
# already ran green (#1192). Delete `ios/build/.ios-test-stamp` to force.
[private]
_ios-test-run tier:
    #!/usr/bin/env bash
    set -euo pipefail
    stamp=ios/build/.ios-test-stamp
    sha="$(git rev-parse HEAD)"
    if [ -z "$(git status --porcelain)" ] && [ -f "$stamp" ]; then
        read -r stamped_sha stamped_tier < "$stamp" || true
        if [ "${stamped_sha:-}" = "$sha" ] && { [ "${stamped_tier:-}" = "full" ] || [ "${stamped_tier:-}" = "{{tier}}" ]; }; then
            echo "✓ HEAD $sha already green at tier '$stamped_tier' on a clean tree — skipping. Delete $stamp to force a re-run."
            exit 0
        fi
    fi
    source scripts/lib/cmux-gate.sh
    cmux_gate_start "just ios-test ({{tier}})"
    trap 'cmux_gate_finish $?' EXIT
    cmux_gate_step 0.05 "waiting for the simulator"
    source scripts/ios-sim-lock.sh
    ios_sim_lock_acquire_for_run
    _ios_test_run_cleanup() {
        local status=$?
        ios_sim_lock_release_with_idle_shutdown "$(just _ios-test-sim-udids 2>/dev/null || true)"
        cmux_gate_finish "$status"
    }
    trap _ios_test_run_cleanup EXIT
    cmux_gate_step 0.15 "build"
    just _ios-test-guard
    just _ios-build-for-testing
    cmux_gate_step 0.5 "test"
    if [ "{{tier}}" = "fast" ]; then
        just _ios-test-without-building -only-testing:IntradaTests 0
    else
        # Two calls, as CI makes. The retry reruns failures in a new process:
        # the flake it recovers from kills the runner process (#1203). Unit and
        # snapshot tests are deterministic and stay strict.
        # Three simulators of our own, not xcodebuild's clones, which refused
        # the runner as Busy (#1480): 40 tests in 219s (2026-12-23, #3268).
        just _ios-test-without-building -only-testing:IntradaTests 0
        just _ios-test-without-building -skip-testing:IntradaTests 1 3
    fi
    # Same exact-tree guard as `check` above (#1204).
    if [ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$sha" ]; then
        printf '%s %s\n' "$sha" "{{tier}}" > "$stamp"
    fi

# Content fingerprint of the ios/ sources the test products are built from:
# tracked blob hashes, plus any uncommitted diff, plus untracked filenames.
# Content rather than mtimes, so a `git pull` or branch switch that restores
# identical bytes is not mistaken for a stale build, and CI's separate build and
# test jobs agree by construction (same commit, clean checkout) with no escape
# hatch. `ios/build`, `ios/generated` and the generated project are gitignored
# and so excluded: CI's test jobs deliberately run without the latter two, and
# `_ios-sync` owns binding freshness in every recipe that builds (#1530).
# Snapshot references are excluded too: a test reads them at run time rather
# than the build compiling them in, so counting them made `ios-snapshots-record`
# fail the guard on the very reference it had just written (#1546).
[private]
_ios-inputs-fingerprint:
    #!/usr/bin/env bash
    set -euo pipefail
    # `ls-tree` rejects an exclude pathspec, so the tracked side is listed as
    # blobs rather than one tree object.
    refs=':(exclude)ios/IntradaTests/__Snapshots__'
    {
        git ls-files -s -- ios "$refs"
        git diff HEAD -- ios "$refs"
        git ls-files -o --exclude-standard ios "$refs"
    } | shasum -a 256 | cut -d' ' -f1

# Regenerate the Xcode project and build the test products (app + .xctest
# bundles) for THIS worktree's pinned iPhone 16 / iOS 26.5 sim, without
# running anything. Shared by `_ios-test-run` (local) and CI's self-hosted
# gate (#1207): the xcodebuild invocation lives in exactly one place so CI and
# local dev can't drift apart.
# No `--use-cache` here: the cache key is project.yml, which a new Swift file
# doesn't change, so a newly added test file silently never joins the target
# and the suite goes green without ever running it (#1456).
# `scripts/ios-run-sim.sh` builds with the same package folder and index
# setting, so the two share Swift (#2733).
[private]
_ios-build-for-testing:
    #!/usr/bin/env bash
    set -euo pipefail
    cd ios
    # A run file is named for its destination, so a pin bump would leave the
    # old one beside the new one and the single-file lookup in
    # `_ios-test-without-building` would have nothing to choose from.
    rm -f build/dd/Build/Products/*.xctestrun
    xcodegen generate
    name="$(just _ios-test-sim-name)"
    udid="$(just _ios-test-sim-udid)"
    [ -n "$udid" ] || udid=$(bash ../scripts/ios-sim-device.sh "$name")
    # Compilation caching (#2926), shared with `scripts/ios-run-sim.sh`.
    source ../scripts/lib/ios-compile-cache.sh
    ios_compile_cache_args
    xcodebuild build-for-testing -project Intrada.xcodeproj -scheme Intrada -sdk iphonesimulator \
        -destination "id=$udid" -derivedDataPath build/dd \
        -clonedSourcePackagesDirPath build/spm -quiet \
        COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGNING_ALLOWED=NO \
        ${IOS_COMPILE_CACHE_ARGS[@]+"${IOS_COMPILE_CACHE_ARGS[@]}"}
    # Swift Testing runs the unit tests in parallel inside one process, still on
    # one simulator (#2741). Set here because XcodeGen writes only on or off for
    # a target, and on would also clone simulators for the XCTest classes.
    run=(build/dd/Build/Products/*.xctestrun)
    # Read first, so a renamed key fails here instead of going quietly serial.
    plutil -extract IntradaTests.InProcessParallelizationEnabled raw "${run[0]}" >/dev/null
    plutil -replace IntradaTests.InProcessParallelizationEnabled -bool true "${run[0]}"
    # Written last, so it only exists for a build that actually succeeded (#1530).
    just _ios-inputs-fingerprint > build/dd/Build/Products/ios-inputs.sha256

# Run already-built tests against THIS worktree's sim (and its extra devices when
# parallel), without rebuilding.
# Driven by the `.xctestrun` the build wrote rather than `-project`/`-scheme`:
# it already names the bundles and their platform.
# `filters` is a space-separated list of xcodebuild `-only-testing:` /
# `-skip-testing:` flags, or "" to run everything the built products contain;
# `retry` is "1" to rerun up to three failed tests once (#1203, #2269), else "0";
# `parallel` is "0" for this worktree's one simulator, "1" for CI's six, or how
# many to deal single tests across and run at once. Shared by `_ios-test-run`,
# `_ios-test-only` and `ios-snapshots-record`, and CI's self-hosted gate, which
# runs the unit and UI tiers as separate steps (#1207).
[private]
_ios-test-without-building filters retry parallel="0":
    #!/usr/bin/env bash
    set -euo pipefail
    cd ios
    started="$(date '+%Y-%m-%d %H:%M:%S')"
    name="$(just _ios-test-sim-name)"
    udid="$(just _ios-test-sim-udid)"
    [ -n "$udid" ] || udid=$(bash ../scripts/ios-sim-device.sh "$name")
    # Booted here, not by xcodebuild: handed a shut-down device it boots it and
    # installs the app while SpringBoard is still starting, SpringBoard never
    # sees that install finish, and every launch is refused as "Busy" (#1648).
    source ../scripts/ios-sim-lock.sh
    ios_sim_boot_wait "$udid" "$name"
    # The device's text size outlives every run, and the snapshots that size
    # themselves read it. Large is the iOS default the references were recorded
    # at; medium, the obvious "reset", fails the self-sizing ones (#1482, #2209).
    xcrun simctl ui "$udid" content_size large
    # With the UI tier sequential the device outlives the run, so the app's
    # UserDefaults would too, and a leftover crash-recovery blob satisfies the
    # resume prompt on its own, hiding a broken save seam (#1480).
    xcrun simctl uninstall "$udid" com.intrada.native >/dev/null 2>&1 || true
    shopt -s nullglob
    runs=(build/dd/Build/Products/*.xctestrun)
    if [ "${#runs[@]}" -ne 1 ]; then
        echo "✗ expected one .xctestrun in ios/build/dd/Build/Products, found ${#runs[@]} — run 'just _ios-build-for-testing' first" >&2
        exit 1
    fi
    # Refuse a build that predates the current ios/ sources. Running the old
    # products means a line you deliberately broke is still intact in the
    # binary, so the test passes, which reads as "this test constrains
    # nothing" and argues for deleting a good test (#1530).
    stamp=build/dd/Build/Products/ios-inputs.sha256
    if [ "$(cat "$stamp" 2>/dev/null || true)" != "$(just _ios-inputs-fingerprint)" ]; then
        echo "✗ ios/ has changed since these test products were built — run 'just _ios-build-for-testing' first." >&2
        echo "  Running them anyway lets a deliberately broken line pass, which is how a good test gets deleted (#1530)." >&2
        exit 1
    fi
    # The flag overrides the run file, so a run of IntradaTests alone drops it to
    # keep the in-process parallel the build set (#2741); anything reaching the
    # UI tests keeps it, one test at a time.
    flags=()
    unit_only=0
    if [ -n "{{filters}}" ]; then
        unit_only=1
        for f in {{filters}}; do
            flags+=("$f")
            case "$f" in -only-testing:IntradaTests | -only-testing:IntradaTests/*) ;; *) unit_only=0 ;; esac
        done
    fi
    [ "$unit_only" = "1" ] || flags=(-parallel-testing-enabled NO ${flags[@]+"${flags[@]}"})
    # Parallel is opt-in per caller. Six measured on the self-hosted M4 (#1824);
    # three on a Mac that is also building (#3268). Devices of our own rather
    # than xcodebuild's clones: its clones ran their first test 60 to 86s into
    # the step and one of six never started (#2269).
    udids=("$udid")
    sims="{{parallel}}"
    [ "$sims" != "1" ] || sims=6
    if [ "$sims" -gt 1 ]; then
        for i in $(seq 2 "$sims"); do
            u="$(just _ios-test-sim-udid "$name-$i")"
            [ -n "$u" ] || u=$(bash ../scripts/ios-sim-device.sh "$name-$i")
            udids+=("$u")
        done
        pids=()
        for u in "${udids[@]:1}"; do
            ios_sim_boot_wait "$u" >/dev/null &
            pids+=($!)
        done
        for p in "${pids[@]}"; do wait "$p"; done
        for u in "${udids[@]:1}"; do
            xcrun simctl ui "$u" content_size large
            xcrun simctl uninstall "$u" com.intrada.native >/dev/null 2>&1 || true
        done
    fi
    seconds=build/ui-class-seconds.tsv
    listed=0
    # `-collect-test-diagnostics never`: after a refused app launch xcodebuild
    # otherwise spends a fixed 600s gathering a sysdiagnose-style bundle nobody
    # reads, which is why a failed full tier took 12 to 21 minutes (#1480).
    # Each device gets its own derived data, so concurrent runs share no logs.
    xcodebuild_on() {
        local device="$1" dd="$2" bundle="$3"
        shift 3
        xcodebuild test-without-building -xctestrun "${runs[0]}" \
            -destination "id=$device" -derivedDataPath "$dd" -quiet \
            -collect-test-diagnostics never -resultBundlePath "$bundle" "$@"
    }
    # Single tests, longest first onto the least loaded device, by what each
    # took last time on this machine. The listing honours the caller's filters,
    # so a test target added later is dealt out rather than skipped (#1456).
    run_dealt() {
        local list=build/ui-test-list.json status=0 i arg part parts=() pids=() dealt=() made=() shared=()
        # A cancelled run sends INT or TERM, which a background job ignores, so without this the xcodebuilds outlive the step (#3180).
        descend() { local c; for c in $(pgrep -P "$1" 2>/dev/null || true); do echo "$c"; descend "$c"; done; }
        stop_dealt() {
            local p c tree=() alive
            trap '' INT TERM
            for p in ${pids[@]+"${pids[@]}"}; do
                while IFS= read -r c; do tree+=("$c"); done < <(descend "$p")
            done
            tree+=(${pids[@]+"${pids[@]}"})
            for p in ${tree[@]+"${tree[@]}"}; do kill -TERM "$p" 2>/dev/null || true; done
            for _ in 1 2 3 4 5 6 7 8 9 10; do
                alive=0
                for p in ${tree[@]+"${tree[@]}"}; do kill -0 "$p" 2>/dev/null && alive=1; done
                [ "$alive" -eq 0 ] && break
                sleep 0.5
            done
            for p in ${tree[@]+"${tree[@]}"}; do kill -KILL "$p" 2>/dev/null || true; done
            exit "$1"
        }
        trap 'stop_dealt 130' INT
        trap 'stop_dealt 143' TERM
        trap 'trap - INT TERM RETURN' RETURN
        rm -rf "$list" build/ui-test-list.xcresult
        xcodebuild test-without-building -xctestrun "${runs[0]}" -destination "id=$udid" \
            -derivedDataPath build/dd -quiet -enumerate-tests -test-enumeration-style flat \
            -test-enumeration-format json -test-enumeration-output-path "$list" \
            -resultBundlePath build/ui-test-list.xcresult "$@" || return 1
        listed="$(python3 ../scripts/ios-ui-shards.py count "$list")" || return 1
        while IFS= read -r line; do dealt+=("$line"); done < <(
            python3 ../scripts/ios-ui-shards.py classes "$list" \
                | python3 ../scripts/ios-ui-shards.py plan "${#udids[@]}" "$seconds")
        # xcodebuild runs the union of its `-only-testing:` flags, so passing the
        # caller's on would have every simulator run the whole list (#3268).
        for arg in "$@"; do
            case "$arg" in -only-testing:*) ;; *) shared+=("$arg") ;; esac
        done
        for i in "${!udids[@]}"; do
            [ -n "${dealt[$i]:-}" ] || continue
            part="${latest%.xcresult}-$((i + 1)).xcresult"
            parts+=("$part")
            (
                start=$(date +%s)
                code=0
                # shellcheck disable=SC2086
                xcodebuild_on "${udids[$i]}" "build/dd-$((i + 1))" "$part" ${shared[@]+"${shared[@]}"} ${dealt[$i]} || code=$?
                echo "  simulator $((i + 1)): $(($(date +%s) - start))s, exit $code, ${dealt[$i]//-only-testing:/}"
                exit "$code"
            ) &
            pids+=($!)
        done
        [ "${#pids[@]}" -gt 0 ] || return 1
        for p in "${pids[@]}"; do wait "$p" || status=1; done
        # A device that wrote no bundle is named, and the rest still count; the
        # total check below then fails the run for the tests it never ran.
        for part in "${parts[@]}"; do
            if [ -d "$part" ]; then made+=("$part"); else echo "✗ no result bundle from ios/$part" >&2; fi
        done
        python3 ../scripts/ios-ui-shards.py once ${made[@]+"${made[@]}"} || unaccounted=1
        if [ "${#made[@]}" -eq 1 ]; then
            mv "${made[0]}" "$latest"
        elif [ "${#made[@]}" -gt 1 ]; then
            xcrun xcresulttool merge "${made[@]}" --output-path "$latest" >/dev/null || status=1
            [ ! -d "$latest" ] || rm -rf "${made[@]}"
        fi
        return "$status"
    }
    # `expect` is the exact number that must pass with none failing, or 0 for
    # "at least one passes". `spread` is "1" for one xcodebuild per device,
    # else one on the source.
    run_tests() {
        local expect="$1" spread="$2" status=0
        shift 2
        latest="build/dd/Logs/Test/run-$(date +%Y%m%d-%H%M%S)-$$-$expect.xcresult"
        if [ "$spread" = "1" ]; then
            run_dealt "$@" || status=$?
        else
            xcodebuild_on "$udid" build/dd "$latest" "$@" || status=$?
        fi
        # `-quiet` prints nothing on success, so a passing run is indistinguishable
        # from one that never started, and a failing one never says how much of the
        # suite got to run. Report the counts the result bundle holds either way:
        # silence is not evidence, and reading it as "no tests ran" cost a session
        # two bogus issues (#1536, #1537).
        if [ ! -d "$latest" ]; then
            echo "✗ no result bundle at ios/$latest: the run never got going." >&2
            bash ../scripts/runner-diagnose.sh --since "$started" || true
            latest=""
            [ "$status" -ne 0 ] || status=1
            return "$status"
        fi
        # Zero passed is a failure even when xcodebuild is happy: that is the shape
        # an empty run would take. A rerun must pass exactly what it was given, or
        # a filter that matched nothing would go green. A dealt run must account
        # for every listed test, or one device running nothing hides behind the
        # other five.
        local total=0 code=0
        [ "$spread" != "1" ] || total="$listed"
        xcrun xcresulttool get test-results summary --path "$latest" \
            | python3 -c 'import json,sys; s=json.load(sys.stdin); e=int(sys.argv[1]); t=int(sys.argv[2]); ran=s["passedTests"]+s["failedTests"]+s["skippedTests"]; print("{} passed, {} failed, {} skipped".format(s["passedTests"], s["failedTests"], s["skippedTests"])); t and ran != t and print("✗ {} tests listed, {} reported".format(t, ran), file=sys.stderr); sys.exit(1 if s["passedTests"] == 0 or (e and (s["passedTests"] != e or s["failedTests"])) else 3 if t and ran != t else 0)' "$expect" "$total" || code=$?
        [ "$code" -ne 3 ] || unaccounted=1
        [ "$code" -eq 0 ] || [ "$status" -ne 0 ] || status=1
        return "$status"
    }
    # A rerun only answers for the tests that failed, so a test that never ran,
    # or ran twice, fails the run whatever the rerun says (#3268).
    unaccounted=0
    status=0
    spread=0
    [ "$sims" -le 1 ] || spread=1
    run_tests 0 "$spread" ${flags[@]+"${flags[@]}"} || status=$?
    [ "$unaccounted" -eq 0 ] || status=1
    [ -z "$latest" ] || python3 ../scripts/ios-ui-shards.py matched "$latest" ${flags[@]+"${flags[@]}"} || status=1
    [ "$spread" != "1" ] || [ -z "$latest" ] \
        || python3 ../scripts/ios-ui-shards.py record "$latest" "$seconds" || true
    [ "$status" -ne 0 ] && [ -n "$latest" ] || exit "$status"
    # A run with no rerun still names each failed test with its message: for a
    # crashed one, xcodebuild's own "Failing tests:" list is blank (#2997).
    if [ "{{retry}}" != "1" ] || [ "$unaccounted" -ne 0 ]; then
        python3 ../scripts/ios-failed-tests.py --no-rerun "$latest" >/dev/null || true
        exit "$status"
    fi
    # xcodebuild's own `-retry-tests-on-failure` reran the whole parallel suite
    # after one flake, adding about 100s to a quarter of CI runs (#2269). More
    # than three failures is a real break, not a flake, so it gets no rerun.
    out="$(python3 ../scripts/ios-failed-tests.py "$latest")" || exit "$status"
    failed=()
    while read -r f; do [ -z "$f" ] || failed+=("$f"); done <<< "$out"
    if [ "${#failed[@]}" -eq 0 ] || [ "${#failed[@]}" -gt 3 ]; then
        exit "$status"
    fi
    echo "↻ rerunning ${#failed[@]} failed test(s) once, on $name"
    ios_sim_boot_wait "$udid" "$name"
    xcrun simctl uninstall "$udid" com.intrada.native >/dev/null 2>&1 || true
    run_tests "${#failed[@]}" 0 -parallel-testing-enabled NO "${failed[@]}"

# Refuse to start while another xcodebuild/XCTestAgent is already running
# against THIS checkout — two overlapping full-suite runs in one checkout
# share a simulator and crash each other's XCUITests (#1192). `xcodebuild` is
# invoked with a relative `-derivedDataPath` (from `cd ios`), so it never
# appears in the process's own command line — every checkout's argv is
# identical text. Match on each candidate process's cwd via `lsof` instead;
# parallel worktrees (distinct cwds, and already on distinct sims) are
# unaffected. Warns rather than blocking on uncommitted `crates/` changes: a
# concurrent core edit by another writer can red this gate with a compile
# error unrelated to the diff under test.
[private]
_ios-test-guard:
    #!/usr/bin/env bash
    set -euo pipefail
    here="$(pwd)/ios"
    for pid in $(pgrep -f 'xcodebuild|XCTestAgent' 2>/dev/null || true); do
        # `|| true`: the pid can exit between pgrep and lsof (a routine race,
        # not exotic) — lsof then fails, and under pipefail that failure
        # propagates through the assignment and aborts the whole script.
        cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')" || true
        if [ "$cwd" = "$here" ]; then
            echo "✗ another xcodebuild/XCTestAgent (pid $pid) is already running in this checkout ($here)." >&2
            echo "  Concurrent full-suite runs in one checkout are never intentional (#1192) — wait for it to finish." >&2
            echo "  Check with: pgrep -fl 'xcodebuild|XCTestAgent'" >&2
            exit 1
        fi
    done
    if [ -n "$(git status --porcelain -- crates/ 2>/dev/null)" ]; then
        echo "⚠ uncommitted changes under crates/ — if another writer is mid-edit to intrada-core, a build failure below may be theirs, not this diff's (#1192)." >&2
    fi

# Per-worktree sim name (basename of the checkout, sanitised to simctl-safe
# chars) so parallel worktrees don't share one device. The device model is
# irrelevant to snapshot output — swift-snapshot-testing pins `.iPhone13`; only
# the iOS 26.5 runtime affects the pixels — so any distinct device is safe.
[private]
_ios-test-sim-name:
    @bash "{{justfile_directory()}}/scripts/ios-sim-name.sh" "$(git rev-parse --show-toplevel)"

# UDID of THIS worktree's snapshot sim, or of the named one (the CI gate's
# extra devices), or empty if it doesn't exist yet.
[private]
_ios-test-sim-udid device="":
    @xcrun simctl list devices --json | python3 -c "import json,sys; d=json.load(sys.stdin)['devices']; print(next((x['udid'] for v in d.values() for x in v if x['name']==sys.argv[1]), ''))" "{{ if device == "" { `just _ios-test-sim-name` } else { device } }}"

# UDIDs of THIS worktree's test sims, the extra ones included, on one line.
[private]
_ios-test-sim-udids:
    #!/usr/bin/env bash
    set -euo pipefail
    name="$(just _ios-test-sim-name)"
    for device in "$name" "$name-2" "$name-3"; do just _ios-test-sim-udid "$device"; done | xargs

# Delete THIS worktree's snapshot sim (created by `ios-test`). Only ever removes
# the device named for the current worktree — never another worktree's or the
# main checkout's, and never a global reset (see the shared-simulator rule).
[doc("Delete this worktree's snapshot simulator, and only that one")]
[group('iOS')]
ios-test-sim-clean:
    #!/usr/bin/env bash
    set -euo pipefail
    base="$(just _ios-test-sim-name)"
    for name in "$base" "$base-2" "$base-3" "$base-4" "$base-5" "$base-6"; do
        udid="$(just _ios-test-sim-udid "$name")"
        if [ -n "$udid" ]; then
            # `simctl delete` refuses a booted device, and `ios-test` leaves its sim
            # booted, so shut it down first (ignore "already shutdown").
            xcrun simctl shutdown "$udid" 2>/dev/null || true
            xcrun simctl delete "$udid" && echo "✓ deleted $name ($udid)"
        elif [ "$name" = "$base" ]; then
            echo "✓ no sim named $name, nothing to clean"
        fi
    done

[doc("Generate the Swift types into ios/generated/SharedTypes with facet")]
[group('iOS')]
ios-typegen:
    #!/usr/bin/env bash
    set -euo pipefail
    # Staged so unchanged Swift keeps its date and a removed type leaves no orphan (#2732).
    staging=$(mktemp -d)
    trap 'rm -rf "$staging"' EXIT
    RUST_LOG=info cargo run -p intrada-ffi --bin codegen --features codegen -- --output-dir "$staging"
    bash scripts/sync-if-changed.sh "$staging/SharedTypes" ios/generated/SharedTypes

[doc("Build the Rust core into ios/generated/IntradaCoreFFI with cargo-swift")]
[group('iOS')]
ios-package profile="debug" slices="all":
    #!/usr/bin/env bash
    set -euo pipefail
    cd crates/intrada-ffi
    if [ "{{profile}}" = "release" ]; then rel="--release"; else rel=""; fi
    # About 3 s against 5 s for all three slices (#2181). `all` stays for
    # anything that can build for a device or an Intel simulator: Xcode, Release, CI tests.
    # `device` is the phone slice alone, for the tester build's archive (#2917).
    case "{{slices}}" in
        sim) where="--target aarch64-apple-ios-sim" ;;
        device) where="--target aarch64-apple-ios" ;;
        all) where="--platforms ios" ;;
        *) echo "✗ slices must be sim, device or all, not '{{slices}}'" >&2; exit 1 ;;
    esac
    # cargo-swift's output is the staging folder; only changed files reach ios/generated (#2732).
    rm -rf IntradaCoreFFI
    cargo swift package --name IntradaCoreFFI $where --lib-type static --features uniffi,store $rel --accept-all
    # Requires cargo-swift 0.9.0 (`cargo install cargo-swift --version =0.9.0`):
    # its bundled uniffi-bindgen matches our uniffi=0.29.4 crate's runtime
    # contract; newer cargo-swift crashes the app with a contract mismatch.
    # cargo-swift nests the modulemap+header one level too deep; the
    # xcframework Info.plist declares HeadersPath=Headers, so canImport fails
    # and the FFI types vanish. Move them up (crux counter example's 0.9 fix).
    xcf=IntradaCoreFFI/RustFramework.xcframework
    moved=0
    for slice in "$xcf"/*/; do
        hd="$slice/headers"
        if [ -d "$hd/RustFramework" ]; then
            mv "$hd/RustFramework/"* "$hd/"; rmdir "$hd/RustFramework"; moved=1
        fi
    done
    [ "$moved" = 1 ] || echo "⚠️  cargo-swift header layout changed — verify canImport(intrada_ffiFFI)"
    bash ../../scripts/sync-if-changed.sh IntradaCoreFFI ../../ios/generated/IntradaCoreFFI
    rm -rf IntradaCoreFFI
    echo "✓ ios/generated/IntradaCoreFFI"

# Regenerate bindings only if intrada-core / intrada-ffi changed since last gen,
# or the framework lacks a slice this caller needs: `all` satisfies `sim`.
[private]
_ios-sync slices="sim":
    #!/usr/bin/env bash
    set -euo pipefail
    stamp=ios/generated/.gen-stamp
    current=$(just _ios-src-hash)
    have="$(cat "$stamp" 2>/dev/null || true)"
    if [ ! -d ios/generated/IntradaCoreFFI ] || [ ! -d ios/generated/SharedTypes ] || { [ "$have" != "$current all" ] && [ "$have" != "$current {{slices}}" ]; }; then
        echo "↻ core changed (or no bindings) — regenerating…"
        just ios-gen {{slices}}
    else
        echo "✓ bindings up to date"
    fi

[private]
_ios-src-hash:
    @find crates/intrada-core/src crates/intrada-ffi/src crates/intrada-store/src crates/intrada-core/Cargo.toml crates/intrada-ffi/Cargo.toml crates/intrada-store/Cargo.toml Cargo.lock -type f -exec shasum {} + | shasum | cut -d' ' -f1
