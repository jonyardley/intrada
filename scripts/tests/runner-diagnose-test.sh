#!/usr/bin/env bash
# Self-test for scripts/runner-diagnose.sh (#3174): the leftover case, the hang
# case, the nothing-found case, the time limits and the justfile wiring. Stub ps,
# sample, log and lsof stand in for the Mac, so nothing real is read or ended.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat >"$tmp/bin/ps" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$PS_LINES"
EOF
cat >"$tmp/bin/sample" <<'EOF'
#!/usr/bin/env bash
echo "stack of $1 for $2 second"
EOF
cat >"$tmp/bin/log" <<'EOF'
#!/usr/bin/env bash
echo "log $*" >>"$LOG_CALLS"
for i in $(seq 1 300); do echo "error line $i"; done
EOF
cat >"$tmp/bin/lsof" <<'EOF'
#!/usr/bin/env bash
case "$3" in 105) echo "n/Users/someone/other-checkout/ios" ;; *) echo "n$ROOT/ios" ;; esac
EOF
cat >"$tmp/bin/kill" <<'EOF'
#!/usr/bin/env bash
echo "kill $*" >>"$LOG_CALLS"
EOF
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" LOG_CALLS="$tmp/calls" ROOT="$root" GITHUB_STEP_SUMMARY="$tmp/summary"

lines="101 1 03:12:44 /Applications/Xcode.app/DTServiceHub
102 5000 00:10 /Applications/Xcode.app/DTServiceHub
103 5000 00:20 /usr/bin/xcodebuild test-without-building
104 1 07:00 /usr/bin/other
105 1 00:30 /usr/bin/xcodebuild test-without-building"
none="104 1 07:00 /usr/bin/other"

pass=0
fail=0
check() { # check <name> <condition exit status>
  if [ "$2" = 0 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "✗ $1" >&2; fi
}
has() { grep -qF -- "$1" <<<"$out"; }
run() {
  : >"$tmp/calls"
  : >"$tmp/summary"
  PS_LINES="$lines" bash "$root/scripts/runner-diagnose.sh" "$@" >"$tmp/stdout" 2>&1
  out="$(cat "$tmp/summary")"
}

run
has "| DTServiceHub | 101 | 1 | 03:12:44 |" && has "| DTServiceHub | 102 | 5000 | 00:10 |"; check "every helper shows its age and parent" $?
has "stack of 101 for 1 second" && has "stack of 102 for 1 second"; check "each helper is sampled for a second" $?
! has "xcodebuild" && ! has "other" && [ ! -s "$tmp/calls" ]; check "no hang: no xcodebuild, no log read, nothing else listed" $?

run 101
has "| DTServiceHub | 101 |" && ! has "| DTServiceHub | 102 |"; check "named pids limit the helpers shown" $?

run --since "2026-12-06 10:00:00"
has "| xcodebuild | 103 | 5000 | 00:20 |" && has "stack of 103 for 1 second"; check "a hang samples the xcodebuild too" $?
! has "| xcodebuild | 105 |" && ! has "stack of 105"; check "an xcodebuild from another checkout is left alone" $?
has "Errors logged since 2026-12-06 10:00:00" && has "error line 200" && ! has "error line 201"; check "the log lines are capped at 200" $?
grep -qF -- "--start 2026-12-06 10:00:00" "$tmp/calls" && grep -qF "testmanagerd" "$tmp/calls"; check "the log is read from the start time for the named services" $?
[ ! -s "$tmp/stdout" ] && ! grep -q "^kill" "$tmp/calls"; check "nothing goes to stdout and nothing is ended" $?

: >"$tmp/calls"
: >"$tmp/summary"
PS_LINES="$none" bash "$root/scripts/runner-diagnose.sh" >"$tmp/stdout" 2>&1
[ ! -s "$tmp/summary" ] && [ ! -s "$tmp/stdout" ] && [ ! -s "$tmp/calls" ]; check "nothing found prints nothing" $?

: >"$tmp/summary"
PS_LINES="$none" bash "$root/scripts/runner-diagnose.sh" --since "2026-12-06 10:00:00" >"$tmp/stdout" 2>&1
out="$(cat "$tmp/summary")"
has "No DTServiceHub or xcodebuild process was running." && has "error line 1"; check "a hang with no process still shows the log" $?

: >"$tmp/calls"
: >"$tmp/summary"
(unset GITHUB_STEP_SUMMARY; PS_LINES="$lines" bash "$root/scripts/runner-diagnose.sh" --since "2026-12-06 10:00:00" >"$tmp/stdout" 2>&1)
[ ! -s "$tmp/stdout" ] && [ ! -s "$tmp/summary" ] && [ ! -s "$tmp/calls" ]; check "without a Summary tab nothing is sampled or read" $?

# A wedged sample or log read is cut off, and a triple backtick in a log line
# cannot close the fence early.
mkdir "$tmp/hang"
printf '#!/usr/bin/env bash\nexec sleep 30\n' >"$tmp/hang/sample"
printf '#!/usr/bin/env bash\nexec sleep 30\n' >"$tmp/hang/log"
chmod +x "$tmp/hang/"*
: >"$tmp/summary"
start=$SECONDS
PATH="$tmp/hang:$PATH" SAMPLE_TIMEOUT=1 LOG_TIMEOUT=1 PS_LINES="$lines" bash "$root/scripts/runner-diagnose.sh" --since "2026-12-06 10:00:00" >/dev/null 2>&1
out="$(cat "$tmp/summary")"
[ $((SECONDS - start)) -lt 15 ] && has "Errors logged since"; check "a hung sample and log read are cut off and the report still finishes" $?
printf '#!/usr/bin/env bash\necho "before \\`\\`\\` after"\n' >"$tmp/hang/sample"
rm "$tmp/hang/log"
: >"$tmp/summary"
PATH="$tmp/hang:$PATH" PS_LINES="$lines" bash "$root/scripts/runner-diagnose.sh" 101 >/dev/null 2>&1
out="$(cat "$tmp/summary")"
has "before ''' after" && ! has 'before ``` after'; check "a fence in a log line is defused" $?

# The justfile calls the diagnosis, with the step's start time, where the run never got going.
grep -qF 'runner-diagnose.sh --since "$started"' <<<"$(grep -A3 'the run never got going' "$root/justfile")"; check "the never-got-going branch passes the start time" $?
grep -qF 'started="$(date' "$root/justfile"; check "the start time is taken from the clock" $?

# The tidy hands the helpers it found to the diagnosis before ending them, and
# calls it not at all when there are none.
cat >"$tmp/diag" <<'EOF'
#!/usr/bin/env bash
echo "diagnose $*" >>"$LOG_CALLS"
EOF
tidy_lines="101 1 /Applications/Xcode.app/DTServiceHub
102 5000 /Applications/Xcode.app/DTServiceHub"
export PS_STATE="$tmp/ps-called"
cat >"$tmp/bin/ps" <<'EOF'
#!/usr/bin/env bash
if [ -e "$PS_STATE" ]; then :; else : >"$PS_STATE"; printf '%s\n' "$PS_LINES"; fi
EOF
: >"$tmp/calls"; rm -f "$PS_STATE"
PS_LINES="$tidy_lines" TIDY_GRACE=0 RUNNER_DIAGNOSE="$tmp/diag" bash "$root/scripts/runner-tidy.sh" orphans >/dev/null 2>&1
[ "$(paste -sd '|' "$tmp/calls")" = "diagnose 101|kill -TERM 101" ]; check "the tidy records the leftovers before ending them" $?
: >"$tmp/calls"; rm -f "$PS_STATE"
PS_LINES="104 1 /usr/bin/other" TIDY_GRACE=0 RUNNER_DIAGNOSE="$tmp/diag" bash "$root/scripts/runner-tidy.sh" orphans >/dev/null 2>&1
[ ! -s "$tmp/calls" ]; check "the tidy with no leftovers records nothing" $?

echo "runner-diagnose: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
