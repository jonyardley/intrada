#!/usr/bin/env bash
# Records, read-only, why UI tests hang on the self-hosted Mac (#3174): each
# Xcode test helper (DTServiceHub) with its age and parent, a 1-second stack
# sample of it, and with --since the error lines the simulator and test services
# logged from then. It writes Markdown to the run's Summary tab
# ($GITHUB_STEP_SUMMARY) when set, else stdout. Nothing is ended or changed.
#   runner-diagnose.sh [--since "YYYY-MM-DD HH:MM:SS"] [pid ...]
# Pids name the helpers to show (default: every DTServiceHub). With --since a
# hung xcodebuild is sampled too. Failures here never fail the caller.
set -uo pipefail

since=""
if [ "${1:-}" = "--since" ]; then
  since="${2:-}"
  shift 2 || exit 0
fi

procs() {
  ps -axo pid=,ppid=,etime=,command= | awk -v want="$*" -v hung="$since" '
    BEGIN { n = split(want, w, " "); for (i = 1; i <= n; i++) pick[w[i]] = 1 }
    $4 ~ /\/DTServiceHub$/ && (n == 0 || ($1 in pick)) { print "DTServiceHub", $1, $2, $3 }
    hung != "" && $4 ~ /(^|\/)xcodebuild$/ { print "xcodebuild", $1, $2, $3 }'
}

found="$(procs "$@")"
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
      sample "$pid" 1 2>&1 </dev/null | sed -n '1,80p' || true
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
    log show --start "$since" --style compact --predicate \
      '(process == "CoreSimulatorService" OR process == "testmanagerd" OR process == "xcodebuild" OR process == "DTServiceHub") AND messageType == error' \
      2>&1 | sed -n '1,200p' || true
    echo '```'
    echo "</details>"
  fi
} >>"${GITHUB_STEP_SUMMARY:-/dev/stdout}"
exit 0
