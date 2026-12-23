#!/usr/bin/env bash
# Self-test for scripts/ios-ui-shards.py (#2269, #3251): how the CI gate deals
# single UI tests across its simulators, and what a run records for the next.
# A stub `xcrun` serves the result bundle's JSON from a fixture file.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/scripts/ios-ui-shards.py"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat >"$tmp/bin/xcrun" <<'EOF'
#!/usr/bin/env bash
cat "$FIXTURE"
EOF
chmod +x "$tmp/bin/xcrun"
export PATH="$tmp/bin:$PATH"

pass=0
fail=0
expect() {
  local name="$1" want="$2" got="$3"
  if [ "$want" = "$got" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf '✗ %s\n  want: %s\n  got:  %s\n' "$name" "$want" "$got"
  fi
}

# plan SHARDS SECONDS_FILE TEST... -> shards joined by " | ", flags stripped
plan() {
  local shards="$1" seconds="$2"
  shift 2
  printf 'IntradaUITests/%s\n' "$@" | python3 "$script" plan "$shards" "$seconds" \
    | sed 's/-only-testing:IntradaUITests\///g' | paste -sd'|' - | sed 's/|/ | /g'
}

measured="$tmp/measured.tsv"
printf 'IntradaUITests/%s\t%s\n' \
  Recovery/testResume 60 Recovery/testDiscard 50 Recovery/testSheet 40 \
  Profile/testSave 30 Profile/testIcon 20 >"$measured"

expect "a class is split: its longest tests start apart and the rest fill the gaps" \
  "Recovery/testResume() | Recovery/testDiscard() Profile/testIcon() | Recovery/testSheet() Profile/testSave()" \
  "$(plan 3 "$measured" 'Profile/testIcon()' 'Profile/testSave()' 'Recovery/testDiscard()' 'Recovery/testResume()' 'Recovery/testSheet()')"

expect "a test with no measurement weighs the median, not the front of the queue" \
  "Recovery/testResume() | New/testNew() Profile/testIcon()" \
  "$(plan 2 "$measured" 'Recovery/testResume()' 'Profile/testIcon()' 'New/testNew()')"

printf 'IntradaUITests/%s\t%s\n' Alpha 200 Beta 100 Beta/testTwo 10 >"$tmp/stale.tsv"
expect "class totals from before are ignored, by name and in the median" \
  "Alpha/testOne() Gamma/testThree() | Beta/testTwo()" \
  "$(plan 2 "$tmp/stale.tsv" 'Beta/testTwo()' 'Alpha/testOne()' 'Gamma/testThree()')"

printf 'IntradaUITests/%s\t%s\n' 'Swift/scales()' 90 'scales()' 80 Alpha/testOne 10 >"$tmp/swift.tsv"
expect "a Swift Testing name keeps its brackets and its measurement, in a suite or not" \
  "Swift/scales() | scales() Alpha/testOne()" \
  "$(plan 2 "$tmp/swift.tsv" 'Alpha/testOne()' 'scales()' 'Swift/scales()')"

expect "with nothing measured, every test weighs the same and deals in name order" \
  "A/testA() A/testC() | A/testB()" \
  "$(plan 2 "$tmp/missing.tsv" 'A/testC()' 'A/testA()' 'A/testB()')"

expect "more simulators than tests leaves the spare ones empty" \
  "A/testA() |  | " \
  "$(plan 3 "$tmp/missing.tsv" 'A/testA()')"

expect "a test listed twice runs once" \
  "A/testA() | " \
  "$(plan 2 "$tmp/missing.tsv" 'A/testA()' 'A/testA()')"

printf 'IntradaUITests/A/testA\tnot a number\nIntradaUITests/A/testB\t50\n' >"$tmp/garbled.tsv"
expect "an unreadable duration counts as unmeasured" \
  "A/testA() | A/testB()" \
  "$(plan 2 "$tmp/garbled.tsv" 'A/testA()' 'A/testB()')"

cat >"$tmp/list.json" <<'EOF'
{"errors": [], "values": [{"disabledTests": [{"identifier": "IntradaUITests/OffUITests/testOff()"}],
  "enabledTests": [{"identifier": "IntradaUITests/ProfileUITests/testEdit()"},
    {"identifier": "IntradaUITests/ProfileUITests/testDefaults()"},
    {"identifier": "IntradaUITests/ClickBarUITests/testBar()"}, {"identifier": "bare"}]}]}
EOF
expect "every enabled test, in listing order; disabled and malformed ones dropped" \
  "IntradaUITests/ProfileUITests/testEdit() IntradaUITests/ProfileUITests/testDefaults() IntradaUITests/ClickBarUITests/testBar()" \
  "$(python3 "$script" classes "$tmp/list.json" | paste -sd' ' -)"
expect "the count is every enabled test, for the run to account for" \
  "4" "$(python3 "$script" count "$tmp/list.json")"

url=test://com.apple.xcode/Intrada/IntradaUITests
cat >"$tmp/tests.json" <<EOF
{"testNodes": [{"nodeType": "UI test bundle", "name": "IntradaUITests", "children": [
  {"nodeType": "Test Suite", "name": "AlphaUITests", "children": [
    {"nodeType": "Test Case", "nodeIdentifierURL": "$url/AlphaUITests/testOne", "durationInSeconds": 10.25},
    {"nodeType": "Test Case", "nodeIdentifierURL": "$url/AlphaUITests/testTwo", "durationInSeconds": 50}]},
  {"nodeType": "Test Case", "nodeIdentifierURL": "$url/scales()", "durationInSeconds": 3},
  {"nodeType": "Test Suite", "name": "GammaUITests", "children": [
    {"nodeType": "Test Case", "nodeIdentifierURL": "$url/GammaUITests/testThree"}]}]}]}
EOF
printf 'IntradaUITests/%s\t%s\n' AlphaUITests/testTwo 99.0 BetaUITests/testFour 7.0 \
  >"$tmp/recorded.tsv"
printed="$(FIXTURE="$tmp/tests.json" python3 "$script" record bundle "$tmp/recorded.tsv")"
expect "a run replaces the tests it measured, keeps the rest, and skips a case with no duration" \
  "IntradaUITests/AlphaUITests/testOne	10.2 IntradaUITests/AlphaUITests/testTwo	50.0 IntradaUITests/BetaUITests/testFour	7.0 IntradaUITests/scales()	3.0" \
  "$(paste -sd' ' "$tmp/recorded.tsv")"

expect "the log names each measured test's seconds, longest first" \
  "    50.0s  IntradaUITests/AlphaUITests/testTwo|    10.2s  IntradaUITests/AlphaUITests/testOne|     3.0s  IntradaUITests/scales()" \
  "$(paste -sd'|' - <<<"$printed")"

FIXTURE="$tmp/tests.json" python3 "$script" record bundle "$tmp/fresh.tsv" >/dev/null
expect "the first run writes the file" "3" "$(wc -l <"$tmp/fresh.tsv" | tr -d ' ')"

says() {
  FIXTURE="$tmp/tests.json" python3 "$script" "$@" 2>&1 && echo ok
}
ui=-only-testing:IntradaUITests
expect "every name that ran is matched: a class, a method, a Swift test" "ok" \
  "$(says matched bundle "$ui/GammaUITests" "$ui/AlphaUITests/testOne" "$ui/scales()")"
expect "a wrong name among good ones is refused by name" \
  "✗ IntradaUITests/Alpha matched no test" \
  "$(says matched bundle "$ui/AlphaUITests" "$ui/Alpha")"
expect "a run with no names has nothing to match" "ok" \
  "$(says matched bundle -skip-testing:IntradaTests)"
expect "tests on one simulator each are accepted" "ok" "$(says once bundle)"
expect "a test two simulators both ran is refused" \
  "✗ IntradaUITests/AlphaUITests/testOne ran on more than one simulator" \
  "$(says once bundle bundle | head -1)"

echo "ios-ui-shards-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
