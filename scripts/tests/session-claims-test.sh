#!/usr/bin/env bash
# Self-test for scripts/session-claims.sh (#1703): lists in-flight issues
# with their claimed branch and open PR, caches the result for a few
# minutes, and stays silent when gh is unavailable.
#
# The fake `gh issue view` holds real comment JSON and applies whatever `-q`
# expression the script passes with real jq, so a broken jq program fails
# this suite instead of being ignored by a fake that just echoes text.
set -euo pipefail
source "$(dirname "$0")/../lib/contains.sh"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/scripts/session-claims.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/fixtures" "$work/repo"

cat >"$work/bin/gh" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail

cmd="$1"; shift
sub="${1:-}"

case "$cmd $sub" in
  "issue list")
    echo '[{"number":42,"title":"Fix the thing"},{"number":43,"title":"Do the other thing"},{"number":44,"title":"Parked thing"},{"number":45,"title":"Quiet claim, fresh branch commit"},{"number":46,"title":"Old claim, branch head older than claim"},{"number":47,"title":"New claim on old branch"},{"number":48,"title":"Draft PR with no closing keyword"},{"number":49,"title":"Commit lookup fails"},{"number":50,"title":"Comment lookup fails"}]'
    ;;
  "pr list")
    echo '[{"number":7,"headRefName":"branch-b","closingIssuesReferences":[{"number":43}]},{"number":9,"headRefName":"refs-branch","closingIssuesReferences":[]}]'
    ;;
  "api "*)
    case "$1" in
      */commits/parked-branch) cat "$FIXTURES/head_parked.json" ;;
      */commits/active-branch) cat "$FIXTURES/head_active.json" ;;
      */commits/empty-branch) cat "$FIXTURES/head_empty.json" ;;
      */commits/old-branch) cat "$FIXTURES/head_old.json" ;;
      */commits/refs-branch) cat "$FIXTURES/head_old.json" ;;
      */commits/error-branch) echo "HTTP 502" >&2; exit 1 ;;
      *) echo '{}' ;;
    esac | jq -r "${3:-.}"
    ;;
  "issue view")
    number="$2"
    shift 2
    if [ -e "$FIXTURES/comments_$number.fail" ]; then echo "HTTP 502" >&2; exit 1; fi
    echo "$number" >>"$FIXTURES/view_calls"
    q=""
    args=("$@")
    for i in "${!args[@]}"; do
      if [ "${args[$i]}" = "-q" ]; then q="${args[$((i + 1))]}"; fi
    done
    body="$(cat "$FIXTURES/comments_$number.json" 2>/dev/null || echo '{"comments":[]}')"
    if [ -n "$q" ]; then
      printf '%s' "$body" | jq -r "$q"
    else
      printf '%s' "$body"
    fi
    ;;
  *)
    echo "fake gh: unhandled invocation: $cmd $sub $*" >&2
    exit 1
    ;;
esac
FAKE
chmod +x "$work/bin/gh"

# #42: a non-claim comment with a backtick token first, then the live claim.
cat >"$work/fixtures/comments_42.json" <<'JSON'
{"comments":[
  {"body":"Discussed on Slack, sounds like `some-other-repo` for the fixture."},
  {"body":"Claimed: branch `branch-a`, doing it."}
]}
JSON

# #43: two Claimed comments; the newest one wins.
cat >"$work/fixtures/comments_43.json" <<'JSON'
{"comments":[
  {"body":"Claimed: branch `stale-branch`, doing it."},
  {"body":"Claimed: branch `branch-b`, doing it."}
]}
JSON

# #44 to #46 have no PR. Claim dates are fixed far back or built from now, so
# nothing here calls GitHub and the one-day line is crossed on purpose.
now_iso="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
cat >"$work/fixtures/comments_44.json" <<'JSON'
{"comments":[{"body":"Claimed: branch `parked-branch`, doing it.","createdAt":"2026-11-01T09:00:00Z"}]}
JSON
echo '{"commit":{"committer":{"date":"2026-11-02T10:00:00Z"}}}' >"$work/fixtures/head_parked.json"
cat >"$work/fixtures/comments_45.json" <<JSON
{"comments":[{"body":"Claimed: branch \`active-branch\`, doing it.","createdAt":"2026-11-01T09:00:00Z"}]}
JSON
echo "{\"commit\":{\"committer\":{\"date\":\"$now_iso\"}}}" >"$work/fixtures/head_active.json"
cat >"$work/fixtures/comments_46.json" <<'JSON'
{"comments":[{"body":"Claimed: branch `empty-branch`, doing it.","createdAt":"2026-11-03T09:00:00Z"}]}
JSON
echo '{"commit":{"committer":{"date":"2026-10-01T10:00:00Z"}}}' >"$work/fixtures/head_empty.json"
echo '{"commit":{"committer":{"date":"2026-10-01T10:00:00Z"}}}' >"$work/fixtures/head_old.json"
# #47: a claim made just now on a branch whose newest commit is weeks old.
cat >"$work/fixtures/comments_47.json" <<JSON
{"comments":[{"body":"Claimed: branch \`old-branch\`, taking over.","createdAt":"$now_iso"}]}
JSON
# #48: an old claim, but a draft PR on the branch that only says "Refs #48".
cat >"$work/fixtures/comments_48.json" <<'JSON'
{"comments":[{"body":"Claimed: branch `refs-branch`, doing it.","createdAt":"2026-11-01T09:00:00Z"}]}
JSON
# #49: old claim, the commit lookup errors. #50: the comment lookup errors.
cat >"$work/fixtures/comments_49.json" <<'JSON'
{"comments":[{"body":"Claimed: branch `error-branch`, doing it.","createdAt":"2026-11-01T09:00:00Z"}]}
JSON
touch "$work/fixtures/comments_50.fail"

export FIXTURES="$work/fixtures"

git -C "$work/repo" init -q -b main
git -C "$work/repo" config user.email "test@example.com"
git -C "$work/repo" config user.name "Test"
git -C "$work/repo" commit -q --allow-empty -m init

pass=0
fail=0

check() {
  local haystack="$1" desc="$2" needle="$3"
  if contains "$needle" "$haystack"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf '✗ %s\n    expected to find: %s\n    saw: %s\n' "$desc" "$needle" "$haystack" >&2
  fi
}

refute() {
  local haystack="$1" desc="$2" needle="$3"
  if contains "$needle" "$haystack"; then
    fail=$((fail + 1))
    printf '✗ %s\n    did not expect: %s\n' "$desc" "$needle" >&2
  else
    pass=$((pass + 1))
  fi
}

# ── Lists both issues, one with a PR, one without ───────────────────────────

out="$(cd "$work/repo" && PATH="$work/bin:$PATH" INTRADA_CLAIMS_CACHE_TTL=180 "$script")"
check "$out" "names the first issue" "#42: Fix the thing"
check "$out" "ignores a non-claim comment's backtick token" "branch branch-a"
check "$out" "the newest Claimed comment wins, not the first" "branch branch-b"
refute "$out" "the newest Claimed comment wins, not the first" "stale-branch"
check "$out" "names its open PR" "PR #7"

# ── Parked claims: no open PR and a day of silence ─────────────────────────

check "$out" "a claim with no PR and an old branch commit is parked, dated by the commit" "branch parked-branch, parked since 2026-11-02, take over or close"
check "$out" "a claim with a branch commit inside the day is still in flight" "branch active-branch"
refute "$out" "a claim with a branch commit inside the day is still in flight" "active-branch, parked"
check "$out" "a claim with no branch commits is dated by the claim comment" "branch empty-branch, parked since 2026-11-03, take over or close"
refute "$out" "an issue with an open PR is never parked" "branch-b, parked"
check "$out" "a newer claim on an old branch is in flight" "branch old-branch"
refute "$out" "a newer claim on an old branch is in flight" "old-branch, parked"
check "$out" "a PR on the branch without a closing keyword counts" "branch refs-branch, PR #9"
refute "$out" "a PR on the branch without a closing keyword counts" "refs-branch, parked"
refute "$out" "an API error on the commit lookup is not parked" "error-branch, parked"
check "$out" "an API error on the commit lookup falls back to in flight" "branch error-branch"
refute "$out" "an API error on the comment lookup is not parked" "branch unknown, parked"
views_for_42="$(grep -c '^42$' "$work/fixtures/view_calls" || true)"
if [ "$views_for_42" -eq 1 ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  printf '✗ comment lookup runs once per issue, ran %s times\n' "$views_for_42" >&2
fi

# ── Serves from cache within the TTL, without calling gh again ─────────────

echo "gh: should not run again" >"$work/bin/gh"
chmod +x "$work/bin/gh"
cached_out="$(cd "$work/repo" && PATH="$work/bin:$PATH" INTRADA_CLAIMS_CACHE_TTL=180 "$script")"
if [ "$cached_out" = "$out" ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  printf '✗ cache: expected the cached output unchanged\n    saw: %s\n' "$cached_out" >&2
fi

# ── Silent when gh is missing ────────────────────────────────────────────────
# A PATH with no `gh` at all, not just one without the fake: the machine
# running this test may have a real gh installed elsewhere on PATH.

empty_bin="$work/empty-bin"
mkdir -p "$empty_bin"
for tool in bash git date stat cat grep mkdir dirname; do
  path="$(command -v "$tool")"
  ln -s "$path" "$empty_bin/$tool"
done

missing_out="$(cd "$work/repo" && PATH="$empty_bin" "$script" 2>&1)"
run_status=0
( cd "$work/repo" && PATH="$empty_bin" "$script" ) || run_status=$?
if [ -z "$missing_out" ] && [ "$run_status" -eq 0 ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  printf '✗ offline: expected silent success, got status=%s output=%s\n' "$run_status" "$missing_out" >&2
fi

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
