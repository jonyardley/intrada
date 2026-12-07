#!/usr/bin/env bash
# Writes read-only Mac runner diagnosis (#3174) to the run Summary tab: runner-diagnose.sh [--since "YYYY-MM-DD HH:MM:SS"] [pid ...]
set -uo pipefail

[ -n "${GITHUB_STEP_SUMMARY:-}" ] || exit 0
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }
fence() { sed "s/\`\`\`/'''/g"; }
here() {
  local d
  d="$(limit 5 lsof -a -p "$1" -d cwd -Fn 2>/dev/null </dev/null | sed -n 's/^n//p')"
  case "$d" in "$root" | "$root"/*) return 0 ;; esac
  return 1
}

since=""
if [ "${1:-}" = "--since" ]; then
  since="${2:-}"
  shift 2 || exit 0
fi

procs() {
  ps -axo pid=,ppid=,etime=,command= | awk -v want="$*" -v hung="$since" '
    BEGIN { n = split(want, w, " "); for (i = 1; i <= n; i++) pick[w[i]] = 1 }
    $4 ~ /\/DTServiceHub$/ && (n == 0 || ($1 in pick)) { print "DTServiceHub", $1, $2, $3 }
    $4 ~ /(^|\/)xcodebuild$/ && (hung != "" || ($1 in pick)) { print "xcodebuild", $1, $2, $3 }'
}

found=""
while read -r name pid ppid age; do
  [ -n "$name" ] || continue
  [ "$name" != xcodebuild ] || here "$pid" || continue
  found+="$name $pid $ppid $age"$'\n'
done < <(procs "$@")
found="${found%$'\n'}"
[ -n "$found" ] || [ -n "$since" ] || exit 0

{
  echo "### Mac runner diagnosis"
  echo
  if [ -n "$found" ]; then
    echo "| Process | Pid | Parent | Age |"
    echo "| --- | --- | --- | --- |"
    while read -r name pid ppid age; do echo "| $name | $pid | $ppid | $age |"; done <<<"$found"
    while read -r name pid _; do
      echo
      echo "<details><summary>Stack sample of $name $pid</summary>"
      echo
      echo '```'
      limit "${SAMPLE_TIMEOUT:-20}" sample "$pid" 1 2>&1 </dev/null | fence | sed -n '1,80p' || true
      echo '```'
      echo "</details>"
    done <<<"$found"
  else
    echo "No DTServiceHub or xcodebuild process was running."
  fi
  if [ -n "$since" ]; then
    echo
    echo "<details><summary>Errors logged since $since (first 200 lines)</summary>"
    echo
    echo '```'
    limit "${LOG_TIMEOUT:-60}" log show --start "$since" --style compact --predicate \
      '(process == "CoreSimulatorService" OR process == "testmanagerd" OR process == "xcodebuild" OR process == "DTServiceHub") AND messageType == error' \
      2>&1 </dev/null | fence | sed -n '1,200p' || true
    echo '```'
    echo "</details>"
  fi
} >>"$GITHUB_STEP_SUMMARY"
exit 0
