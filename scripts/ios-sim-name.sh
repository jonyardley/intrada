#!/usr/bin/env bash
# Prints the test simulator name for a worktree folder: the one place the rule
# lives, used by `_ios-test-sim-name` in the justfile and by ios-sim-sweep.sh.
# The folder's basename is cut to simctl-safe characters so parallel worktrees
# never share a device.
#
# Usage: bash scripts/ios-sim-name.sh <worktree-folder>

set -euo pipefail

[ $# -eq 1 ] && [ -n "$1" ] || { echo "usage: ios-sim-name.sh <worktree-folder>" >&2; exit 2; }
printf 'intrada-test-26-5-%s\n' "$(basename "$1" | tr -c 'A-Za-z0-9_-' '-' | sed 's/-*$//')"
