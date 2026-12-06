#!/usr/bin/env bash
# Prints the test simulator name for a worktree folder: the one place the rule
# lives, used by `_ios-test-sim-name` in the justfile and by ios-sim-sweep.sh.
# The folder's basename is cut to simctl-safe characters so parallel worktrees
# never share a device. With `live` as the second argument it prints the
# live-check simulator's name instead (iOS 27, see ios-sim-live.sh).
#
# Usage: bash scripts/ios-sim-name.sh <worktree-folder> [live]

set -euo pipefail

[ $# -ge 1 ] && [ $# -le 2 ] && [ -n "$1" ] && { [ $# -eq 1 ] || [ "$2" = "live" ]; } \
  || { echo "usage: ios-sim-name.sh <worktree-folder> [live]" >&2; exit 2; }
prefix="intrada-test-26-5-"
[ "${2:-}" != "live" ] || prefix="intrada-live-"
printf '%s%s\n' "$prefix" "$(basename "$1" | tr -c 'A-Za-z0-9_-' '-' | sed 's/-*$//')"
