#!/usr/bin/env bash
# Keeps the self-hosted Mac's disk clear after each gate run (#2983): deletes
# spare simulators every run and, on a push to main only (TIDY_RUNTIMES=true),
# old iOS runtimes. A failed delete is a warning; the next run tries again.
set -euo pipefail

if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != "orphans" ]; }; then
  echo "usage: runner-tidy.sh [orphans]" >&2
  exit 2
fi

# A cancelled run leaves its test xcodebuilds running (#3180); none of the current job runs here, so they go first, orphaning helpers found below.
snapshot() { ps -axo pid=,ppid=,command=; }
leftovers() {
  awk '$3 ~ /(^|\/)xcodebuild$/ && index($0, "test-without-building") && index($0, "build/dd/Build/Products/Intrada_") {print $1}'
}
# await_gone <filter> <pids>: polls until none of the pids still match, up to
# TIDY_GRACE seconds, and prints those that remain.
await_gone() {
  local fn="$1" tries=0 max=$((${TIDY_GRACE:-3} * 2)) left
  shift
  [ "$#" -gt 0 ] || return 0
  while :; do
    left="$(snapshot | "$fn" | grep -Fx -f <(printf '%s\n' "$@") || true)"
    if [ -z "$left" ] || [ "$tries" -ge "$max" ]; then break; fi
    tries=$((tries + 1))
    sleep 0.5
  done
  echo "$left"
}
count() { grep -c . <<<"$1" || true; }
snap="$(snapshot)"
leftover="$(leftovers <<<"$snap")"
remaining=""
if [ -n "$leftover" ]; then
  bash "${RUNNER_DIAGNOSE:-$(dirname "${BASH_SOURCE[0]}")/runner-diagnose.sh}" $leftover || true
  for pid in $leftover; do env kill -TERM "$pid" 2>/dev/null || true; done
  stuck="$(await_gone leftovers $leftover)"
  for pid in $stuck; do env kill -KILL "$pid" 2>/dev/null || true; done
  # shellcheck disable=SC2086
  remaining="$(await_gone leftovers $stuck)"
  for pid in $remaining; do echo "::warning::Could not end xcodebuild $pid."; done
  snap="$(snapshot)"
fi
echo "ended $(($(count "$leftover") - $(count "$remaining"))) leftover xcodebuild process(es)"

# Xcode's test helper (DTServiceHub) left behind with its xcodebuild gone, so
# its parent is launchd (pid 1), hung every later UI-test listing (#3171). A
# helper with a live parent belongs to a running test and is never touched. Only
# the executable is matched, as simulator-side helpers live under a runtime path.
orphans() {
  awk '$2 == 1 && $3 ~ /\/DTServiceHub$/ {print $1}'
}
found="$(orphans <<<"$snap")"
# Recorded before anything is ended, since ending them erases the evidence (#3174).
[ -z "$found" ] || bash "${RUNNER_DIAGNOSE:-$(dirname "${BASH_SOURCE[0]}")/runner-diagnose.sh}" $found || true
for pid in $found; do env kill -TERM "$pid" 2>/dev/null || true; done
left="$(await_gone orphans $found)"
for pid in $left; do env kill -KILL "$pid" 2>/dev/null || true; done
remaining="$(await_gone orphans $left)"
for pid in $remaining; do echo "::warning::Could not end DTServiceHub $pid."; done
ended=$(($(count "$found") - $(count "$remaining")))
echo "ended $ended orphaned DTServiceHub process(es)"
[ "${1:-}" != "orphans" ] || exit 0

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ci="${RUNNER_HEALTH_CI_FILE:-$root/.github/workflows/ci.yml}"
runtime="${SELFHOSTED_IOS_RUNTIME:-$(sed -n 's/^  SELFHOSTED_IOS_RUNTIME: "\(.*\)"$/\1/p' "$ci" 2>/dev/null | head -1)}"
# With no pin every runtime would look old, so refuse rather than take them all.
if [ "${TIDY_RUNTIMES:-}" = "true" ] && [ -z "$runtime" ]; then
  echo "::error::No iOS runtime pin found in ci.yml, so nothing is deleted."
  exit 1
fi

# Kept: the test devices, the clone template (#1904) and main's smoke device.
for udid in $(xcrun simctl list devices --json | python3 -c "
import json, sys
for group in json.load(sys.stdin)['devices'].values():
    for d in group:
        n = d['name']
        if not (n.startswith(('intrada-test-', 'intrada-template-')) or n == 'iPhone 16'):
            print(d['udid'])
"); do
  echo "deleting simulator $udid"
  xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
  xcrun simctl delete "$udid" || echo "::warning::Could not delete simulator $udid."
done

# Main only: a pull request may change the pin, and its pin would take main's
# runtime. Kept: the pin and its patch releases, and the newest, in case Xcode
# needs its own.
if [ "${TIDY_RUNTIMES:-}" = "true" ]; then
  for id in $(xcrun simctl runtime list -j | python3 -c "
import json, sys
pin = sys.argv[1]
def key(v):
    return tuple(int(p) if p.isdigit() else 0 for p in v.split('.'))
ios = [r for r in json.load(sys.stdin).values()
       if r.get('platformIdentifier') == 'com.apple.platform.iphonesimulator']
newest = max((key(r.get('version', '')) for r in ios), default=None)
for r in ios:
    v = r.get('version', '')
    if v == pin or v.startswith(pin + '.') or key(v) == newest or not r.get('deletable'):
        continue
    print(r['identifier'])
" "$runtime"); do
    echo "deleting iOS runtime $id"
    xcrun simctl runtime delete "$id" || echo "::warning::Could not delete iOS runtime $id."
  done
fi

df -h /System/Volumes/Data 2>/dev/null | tail -1 || true
