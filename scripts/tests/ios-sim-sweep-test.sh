#!/usr/bin/env bash
# Self-test for scripts/ios-sim-sweep.sh: leftover test sims are deleted, those
# of live worktrees, templates, booted devices and other names are kept, and a
# dry run deletes nothing. A stub `xcrun` keeps each device as a file and a
# throwaway git repo supplies the worktrees, so no real simulator is touched.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/scripts/ios-sim-sweep.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin" "$tmp/state"
cat >"$tmp/bin/xcrun" <<'PYEOF'
#!/usr/bin/env python3
import json, os, sys

state = os.environ["SIM_STATE"]
cmd, args = sys.argv[2], sys.argv[3:]
if cmd == "list":
    devices = [json.load(open(os.path.join(state, u))) for u in os.listdir(state)]
    print(json.dumps({"devices": {"iOS-26-5": devices}}))
elif cmd == "delete":
    if args[0] == os.environ.get("STUB_FAIL_DELETE"):
        sys.exit(1)
    os.remove(os.path.join(state, args[0]))
PYEOF
chmod +x "$tmp/bin/xcrun"
export PATH="$tmp/bin:$PATH" SIM_STATE="$tmp/state"

repo="$tmp/main"
git init -q "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$repo" worktree add -q "$tmp/live-wt" -b live-wt
git -C "$repo" worktree add -q "$tmp/gone-wt" -b gone-wt
rm -rf "$tmp/gone-wt"

seed() {
  printf '{"name": "%s", "udid": "%s", "state": "%s"}' "$1" "$1" "$2" >"$SIM_STATE/$1"
}
reseed() {
  find "$SIM_STATE" -type f -delete
  seed intrada-test-26-5-orphan Shutdown
  seed intrada-test-26-5-orphan-two Shutdown
  seed intrada-test-26-5-main Shutdown
  seed intrada-test-26-5-live-wt Shutdown
  seed intrada-test-26-5-gone-wt Shutdown
  seed intrada-test-26-5-live-wt-2 Shutdown
  seed intrada-test-26-5-booted-orphan Booted
  seed intrada-template-iPhone-16-iOS26-5 Shutdown
  seed other-device Shutdown
  seed intrada-live-orphan Shutdown
  seed intrada-live-live-wt Shutdown
  seed intrada-live-booted-orphan Booted
}
sweep() {
  (cd "$repo" && bash "$script" "$@" 2>"$tmp/stderr")
}
present() { test -e "$SIM_STATE/$1"; }

pass=0
fail=0
expect() {
  local desc="$1" want="$2"
  shift 2
  local got=false
  if "$@" 2>/dev/null; then got=true; fi
  if [ "$got" = "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL: $desc (expected $want, got $got)" >&2
  fi
}

reseed
out="$(sweep --dry-run)"
expect "a dry run deletes nothing" true test "$(find "$SIM_STATE" -type f | wc -l)" -eq 12
expect "a dry run names the orphan" true grep -q "would delete intrada-test-26-5-orphan " <<<"$out"
expect "a dry run names the live orphan" true grep -q "would delete intrada-live-orphan " <<<"$out"

out="$(sweep)"
expect "an orphan is deleted" false present intrada-test-26-5-orphan
expect "a second orphan is deleted" false present intrada-test-26-5-orphan-two
expect "each deletion is printed" true test "$(grep -c '^deleted' <<<"$out")" -eq 3
expect "an orphan's live sim is deleted" false present intrada-live-orphan
expect "a live worktree's live sim is kept" true present intrada-live-live-wt
expect "a booted live orphan is kept" true present intrada-live-booted-orphan
expect "the main checkout's sim is kept" true present intrada-test-26-5-main
expect "a live worktree's sim is kept" true present intrada-test-26-5-live-wt
expect "a registered worktree with a missing folder keeps its sim" true present intrada-test-26-5-gone-wt
expect "a live worktree's parallel-run sim is kept" true present intrada-test-26-5-live-wt-2
expect "a booted orphan is kept" true present intrada-test-26-5-booted-orphan
expect "the template is kept" true present intrada-template-iPhone-16-iOS26-5
expect "another name is kept" true present other-device

reseed
STUB_FAIL_DELETE=intrada-test-26-5-orphan sweep >/dev/null
expect "a failed delete still deletes the others" false present intrada-test-26-5-orphan-two
expect "a failed delete leaves that sim" true present intrada-test-26-5-orphan
expect "a failed delete warns" true grep -q "could not delete" "$tmp/stderr"

echo "ios-sim-sweep-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
