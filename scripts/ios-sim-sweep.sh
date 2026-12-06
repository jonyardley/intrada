#!/usr/bin/env bash
# Deletes the simulators of worktrees that no longer exist: every shut-down
# `intrada-test-*` or `intrada-live-*` device whose name no live worktree maps to. Worktrees removed
# by Claude Code, Orca or plain `git worktree remove` leave theirs behind.
# Templates, booted devices and other names are never touched. A failed delete
# warns and carries on. Run from inside the repo whose worktrees count.
#
# Usage: bash scripts/ios-sim-sweep.sh [--dry-run]

set -uo pipefail

dry_run=0
case "${1:-}" in
  "") ;;
  --dry-run) dry_run=1 ;;
  *) echo "usage: ios-sim-sweep.sh [--dry-run]" >&2; exit 2 ;;
esac

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Every worktree git still registers counts as live, folder present or not: an
# unmounted volume must not cost its owner the simulator.
paths="$(git worktree list --porcelain | sed -n 's/^worktree //p')" || { echo "✗ sim sweep: cannot list worktrees" >&2; exit 1; }
[ -n "$paths" ] || { echo "✗ sim sweep: no worktrees listed, nothing deleted" >&2; exit 1; }
live=$'\n'
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  name="$(bash "$root/scripts/ios-sim-name.sh" "$dir")" \
    || { echo "✗ sim sweep: no sim name for $dir, nothing deleted" >&2; exit 1; }
  # Parallel `ios-test` runs add `-2` to `-6` to the name (see ios-test-sim-clean).
  for suffix in "" -2 -3 -4 -5 -6; do live+="$name$suffix"$'\n'; done
  live+="$(bash "$root/scripts/ios-sim-name.sh" "$dir" live)"$'\n'
done <<<"$paths"

devices="$(xcrun simctl list devices --json | python3 -c '
import json, sys
for runtime in json.load(sys.stdin)["devices"].values():
    for d in runtime:
        if d["name"].startswith(("intrada-test-", "intrada-live-")) and d["state"] == "Shutdown":
            print(d["udid"] + " " + d["name"])
')" || { echo "✗ sim sweep: cannot list simulators" >&2; exit 1; }

while read -r udid name; do
  [ -n "$udid" ] || continue
  case "$live" in *$'\n'"$name"$'\n'*) continue ;; esac
  if [ "$dry_run" -eq 1 ]; then
    echo "would delete $name ($udid)"
  elif xcrun simctl delete "$udid" 2>/dev/null; then
    echo "deleted leftover simulator $name"
  else
    echo "! could not delete $name ($udid)" >&2
  fi
done <<<"$devices"
exit 0
