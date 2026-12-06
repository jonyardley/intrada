#!/usr/bin/env bash
# Self-test for the live-check simulator (#3166): its name per worktree, an
# iPhone 17 made once on the newest runtime that supports it, and reuse. A stub
# `xcrun` keeps each device as a file, so no real simulator is touched.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
name_script="$root/scripts/ios-sim-name.sh"
script="$root/scripts/ios-sim-live.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin" "$tmp/state"
cat >"$tmp/bin/xcrun" <<'PYEOF'
#!/usr/bin/env python3
import json, os, sys, uuid

state = os.environ["SIM_STATE"]
with open(os.environ["XCRUN_LOG"], "a") as log:
    log.write(" ".join(sys.argv[2:]) + "\n")
cmd, args = sys.argv[2], sys.argv[3:]
phone = [{"name": "iPhone 17"}]
runtimes = [
    {"identifier": "rt.iOS-26-5", "version": "26.5", "platform": "iOS", "supportedDeviceTypes": phone},
    {"identifier": "rt.iOS-27-0", "version": "27.0", "platform": "iOS", "supportedDeviceTypes": phone},
    {"identifier": "rt.iOS-27-2", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": phone},
    {"identifier": "rt.iOS-27-2-new", "version": "27.2", "platform": "iOS", "supportedDeviceTypes": [{"name": "iPhone 19"}]},
    {"identifier": "rt.watchOS-12", "version": "12.0", "platform": "watchOS", "supportedDeviceTypes": phone},
]
if os.environ.get("STUB_NO_RUNTIME"):
    runtimes = []
if os.environ.get("STUB_OLD_ONLY"):
    runtimes = runtimes[:1]
if cmd == "list" and args[0] == "devices":
    print(json.dumps({"devices": {d["runtime"]: [d] for d in (json.load(open(os.path.join(state, u))) for u in os.listdir(state))}}))
elif cmd == "list" and args[0] == "runtimes":
    print(json.dumps({"runtimes": runtimes}))
elif cmd == "create":
    udid = str(uuid.uuid4()).upper()
    json.dump({"name": args[0], "udid": udid, "runtime": args[2]}, open(os.path.join(state, udid), "w"))
    print(udid)
PYEOF
chmod +x "$tmp/bin/xcrun"
export PATH="$tmp/bin:$PATH" SIM_STATE="$tmp/state" XCRUN_LOG="$tmp/xcrun.log"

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
runtime_of() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["runtime"])' "$SIM_STATE/$1"; }

expect "the live name has its own prefix" true test "$(bash "$name_script" /x/my.tree live)" = "intrada-live-my-tree"
expect "the test name is unchanged" true test "$(bash "$name_script" /x/my.tree)" = "intrada-test-26-5-my-tree"
expect "a second argument other than live is refused" false bash "$name_script" /x/wt other

a="$(bash "$script" intrada-live-a 2>/dev/null)"
expect "a live simulator is created" true test -e "$SIM_STATE/$a"
expect "it takes the newest runtime that supports the device" true test "$(runtime_of "$a")" = "rt.iOS-27-2"
expect "a second run reuses it" true test "$(bash "$script" intrada-live-a 2>/dev/null)" = "$a"
expect "reuse creates nothing" true test "$(find "$SIM_STATE" -type f | wc -l)" -eq 1
b="$(bash "$script" intrada-live-b 2>/dev/null)"
expect "another worktree gets another simulator" true test "$b" != "$a"

rm -f "$SIM_STATE"/*
expect "no supporting runtime fails" false env STUB_NO_RUNTIME=1 bash "$script" intrada-live-c
expect "a failed run creates nothing" true test "$(find "$SIM_STATE" -type f | wc -l)" -eq 0

expect "only iOS 26 fails" false env STUB_OLD_ONLY=1 bash "$script" intrada-live-d
expect "an old-runtime run creates nothing" true test "$(find "$SIM_STATE" -type f | wc -l)" -eq 0
echo '{"name": "intrada-live-e", "udid": "OLD", "runtime": "rt.iOS-26-5"}' >"$SIM_STATE/OLD"
expect "a reused simulator on iOS 26 fails" false bash "$script" intrada-live-e

echo "ios-sim-live-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
