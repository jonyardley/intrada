#!/usr/bin/env bash
# Self-test for runner-tidy.sh orphans (#3180); stub ps replays listings, stub kill only logs.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat >"$tmp/bin/ps" <<'EOF'
#!/usr/bin/env bash
n=$(($(cat "$PS_COUNT" 2>/dev/null || echo 0) + 1))
echo "$n" >"$PS_COUNT"
awk -v n="$n" 'BEGIN { RS = "---\n" } { l[NR] = $0 } END { printf "%s", (n <= NR ? l[n] : l[NR]) }' <<<"$PS_SEQ"
EOF
cat >"$tmp/bin/kill" <<'EOF'
#!/usr/bin/env bash
echo "kill $*" >>"$LOG_CALLS"
EOF
cat >"$tmp/diag" <<'EOF'
#!/usr/bin/env bash
echo "diagnose $*" >>"$LOG_CALLS"
EOF
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" LOG_CALLS="$tmp/calls" PS_COUNT="$tmp/count" TIDY_GRACE=0 RUNNER_DIAGNOSE="$tmp/diag"

mine="build/dd/Build/Products/Intrada_iphonesimulator26.5-arm64.xctestrun"
xb() { echo "$1 $2 /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild test-without-building -xctestrun $mine -destination id=A"; }
hub="/Applications/Xcode.app/DTServiceHub"

pass=0
fail=0
# run_tidy <ps listings separated by --- lines>: sets out and got
run_tidy() {
  : >"$tmp/calls"
  rm -f "$PS_COUNT"
  out="$(PS_SEQ="$1" bash "$root/scripts/runner-tidy.sh" orphans 2>&1)"
  got="$(paste -sd '|' "$tmp/calls")"
}
check() { # check <name> <condition exit status>
  if [ "$2" = 0 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "✗ $1: $got / $out" >&2; fi
}

run_tidy "$(xb 200 50)
$(xb 201 50)
---
---
"
[ "$got" = "diagnose 200 201|kill -TERM 200|kill -TERM 201" ] && grep -qF "ended 2 leftover xcodebuild" <<<"$out"; check "leftover test xcodebuilds are recorded, then ended" $?

run_tidy "$(xb 200 50)
---
$(xb 200 50)
---
"
[ "$got" = "diagnose 200|kill -TERM 200|kill -KILL 200" ]; check "one that survives TERM is killed" $?

run_tidy "$(xb 200 50)
---
$(xb 200 50)
---
$(xb 200 50)
---
$(xb 200 50)
"
[ "$got" = "diagnose 200|kill -TERM 200|kill -KILL 200" ] && grep -qF "Could not end xcodebuild 200" <<<"$out" && grep -qF "ended 0 leftover xcodebuild" <<<"$out"; check "one still there after KILL is a warning and not counted as ended" $?

TIDY_GRACE=1 run_tidy "$(xb 200 50)
---
$(xb 200 50)
---
"
[ "$got" = "diagnose 200|kill -TERM 200" ] && grep -qF "ended 1 leftover xcodebuild" <<<"$out"; check "a slow exit is polled for, not killed" $?

other="300 50 /usr/bin/xcodebuild build -project ios/Intrada.xcodeproj
301 50 /usr/bin/xcodebuild test-without-building -xctestrun /Users/other/build/dd/Build/Products/Other_x.xctestrun
302 50 /bin/bash -c xcodebuild test-without-building -xctestrun $mine"
run_tidy "$other"
[ -z "$got" ] && grep -qF "ended 0 leftover xcodebuild" <<<"$out"; check "another xcodebuild, another run's products and a shell naming one are kept" $?

run_tidy "$(xb 200 50)
400 200 $hub
---
---
400 1 $hub
---
"
[ "$got" = "diagnose 200|kill -TERM 200|diagnose 400|kill -TERM 400" ] && grep -qF "ended 1 orphaned DTServiceHub" <<<"$out"; check "a helper orphaned by the xcodebuild's end is found afterwards and ended" $?

run_tidy "401 1 $hub
402 5000 $hub
---
402 5000 $hub
"
[ "$got" = "diagnose 401|kill -TERM 401" ] && grep -qF "ended 0 leftover xcodebuild" <<<"$out" && grep -qF "ended 1 orphaned DTServiceHub" <<<"$out"; check "with no xcodebuild the helper behaviour is unchanged" $?

run_tidy "500 1 /usr/bin/other"
[ -z "$got" ] && grep -qF "ended 0 leftover xcodebuild" <<<"$out" && grep -qF "ended 0 orphaned DTServiceHub" <<<"$out"; check "nothing found ends nothing and prints the zero counts" $?

# The gate tidies before the unit tests, and the dealt run traps a cancel.
awk '/runner-tidy.sh orphans/ {seen = 1} /just _ios-test-without-building -only-testing:IntradaTests 0/ {exit !seen}' "$root/.github/workflows/ci.yml"; check "ci.yml tidies before the unit tests" $?
grep -qF "trap 'stop_dealt 130' INT" "$root/justfile" && grep -qF "trap 'stop_dealt 143' TERM" "$root/justfile"; check "the dealt run traps INT and TERM" $?

echo "runner-tidy: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
