#!/usr/bin/env bash
# Self-test for scripts/weekly-change-due.sh: one line when 30 or more pull
# requests merged since the last "Weekly change:" row, silent otherwise.
set -euo pipefail
source "$(dirname "$0")/../lib/contains.sh"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/scripts/weekly-change-due.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/repo/docs" "$work/retros"

# The fake gh prints $FAKE_MERGED, or fails when it is "fail", and records
# the search it was given.
cat >"$work/bin/gh" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >"$FAKE_GH_ARGS"
[ "$FAKE_MERGED" = "fail" ] && exit 1
printf '%s\n' "$FAKE_MERGED"
FAKE
chmod +x "$work/bin/gh"
export FAKE_GH_ARGS="$work/gh-args"

git -C "$work/repo" init -q -b main
cat >"$work/repo/docs/harness-log.md" <<'LOG'
| Date | PR | What changed |
|---|---|---|
| 2026-11-30 | #1 | Weekly change: older one |
| 2026-12-10 | #2, conductor#3 | Weekly change: latest one |
| 2026-12-12 | #4 | Out of band: not a weekly change, because red main |
LOG
printf 'Answer: picked, queued (6 Dec)\nAnswer: declined\nAnswer: picked, queued (7 Dec)\n' >"$work/retros/a.md"
printf 'Answer: picked, queued (8 Dec)\n' >"$work/retros/b.md"

pass=0
fail=0
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); printf '✗ %s\n' "$1" >&2; }

run() {
  (cd "$work/repo" && PATH="$work/bin:$PATH" INTRADA_RETROS_DIR="$work/retros" FAKE_MERGED="$1" "$script" 2>&1)
}

out="$(run 34)"
if contains "Weekly change due: 34 changes merged since 10 Dec, 3 retro picks queued." "$out" &&
  contains "Type /retro week when ready." "$out"; then ok; else bad "due: saw $out"; fi
if contains "merged:>=2026-12-10" "$(cat "$FAKE_GH_ARGS")"; then ok; else bad "searches from the last Weekly change row, not an Out of band one"; fi

out="$(run 30)"
if contains "30 changes merged" "$out"; then ok; else bad "due at exactly 30: saw $out"; fi

out="$(run 29)"
if [ -z "$out" ]; then ok; else bad "not due: saw $out"; fi

out="$(run fail)"
if [ -z "$out" ]; then ok; else bad "gh failure: saw $out"; fi

printf '| 2026-12-12 | #4 | Out of band: x |\n' >"$work/repo/docs/harness-log.md"
out="$(run 99)"
if [ -z "$out" ]; then ok; else bad "no Weekly change row: saw $out"; fi

printf '| 2026-12-10 | #2 | Weekly change: latest one |\n' >"$work/repo/docs/harness-log.md"
out="$(cd "$work/repo" && PATH="$work/bin:$PATH" INTRADA_RETROS_DIR="$work/none" FAKE_MERGED=31 "$script" 2>&1)"
if [ "$out" = "Weekly change due: 31 changes merged since 10 Dec. Type /retro week when ready." ]; then ok; else bad "missing folder: saw $out"; fi

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
