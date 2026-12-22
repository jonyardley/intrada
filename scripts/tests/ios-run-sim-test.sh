#!/usr/bin/env bash
# Self-test for the device choice in scripts/ios-run-sim.sh (#2747): the named
# device on the newest iOS, created when missing, never another iPhone such as
# the two-screen iPhone Duo. A stub `xcrun` keeps the devices in a JSON file, so
# no real simulator is touched. The script runs from a copy in a scratch tree,
# since it reads its built app relative to its own folder.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/tree/scripts" "$tmp/tree/ios/build/dd/Build/Products/Debug-iphonesimulator/Intrada.app" "$tmp/bin"
cp "$root/scripts/ios-run-sim.sh" "$root/scripts/ios-sim-lock.sh" "$tmp/tree/scripts/"
script="$tmp/tree/scripts/ios-run-sim.sh"

cat >"$tmp/bin/xcrun" <<'EOF'
#!/usr/bin/env python3
import json, os, sys

state = os.environ["SIM_STATE"]
with open(os.environ["XCRUN_LOG"], "a") as log:
    log.write(" ".join(sys.argv[2:]) + "\n")
    if sys.argv[2] == "launch":
        log.write("watching " + os.environ.get("SIMCTL_CHILD_INJECTION_DIRECTORIES", "nothing") + "\n")
cmd, args = sys.argv[2], sys.argv[3:]

def load(name):
    with open(os.path.join(state, name)) as f:
        return json.load(f)

if cmd == "list" and args[0] == "devices":
    print(json.dumps({"devices": load("devices.json")}))
elif cmd == "list" and args[0] == "runtimes":
    print(json.dumps({"runtimes": load("runtimes.json")}))
elif cmd == "create":
    if os.environ.get("STUB_FAIL_CREATE"):
        sys.exit("stub simctl: create refused")
    devices = load("devices.json")
    udid = "created-" + args[2].rsplit(".", 1)[-1]
    devices.setdefault(args[2], []).append({"name": args[0], "udid": udid})
    with open(os.path.join(state, "devices.json"), "w") as f:
        json.dump(devices, f)
    print(udid)
elif cmd == "io":
    open(args[-1], "w").close()
EOF
chmod +x "$tmp/bin/xcrun"
export PATH="$tmp/bin:$PATH"

export REUSE_BUILD=1
export IOS_SIM_LOCK_DIR="$tmp/lock"
export IOS_SIM_LOCK_TIMEOUT=0
export IOS_SIM_BOOT_TIMEOUT=5
unset SIM_DEVICE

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

# fresh <name> <devices json> <runtimes json>
fresh() {
  export SIM_STATE="$tmp/state-$1" XCRUN_LOG="$tmp/log-$1"
  mkdir "$SIM_STATE"
  printf '%s' "$2" >"$SIM_STATE/devices.json"
  printf '%s' "$3" >"$SIM_STATE/runtimes.json"
  : >"$XCRUN_LOG"
}

run() {
  bash "$script" "$tmp/shot-$1.png" >"$tmp/stdout" 2>"$tmp/stderr"
}

unset SELFHOSTED_IOS_RUNTIME

rt=com.apple.CoreSimulator.SimRuntime
i16='"supportedDeviceTypes": [{"name": "iPhone 16"}, {"name": "iPhone Duo"}]'
runtimes='[
  {"identifier": "'$rt'.iOS-18-9", "platform": "iOS", "version": "18.9", '"$i16"'},
  {"identifier": "'$rt'.watchOS-27-0", "platform": "watchOS", "version": "27.0"},
  {"identifier": "'$rt'.iOS-18-10", "platform": "iOS", "version": "18.10", '"$i16"'}
]'

# ── An iPhone 16 exists: the newest one wins, never the Duo ──

fresh named '{
  "'$rt'.iOS-17-5": [{"name": "iPhone 16", "udid": "sixteen-old"}],
  "'$rt'.iOS-18-2": [{"name": "iPhone 16", "udid": "sixteen-new"}, {"name": "iPhone Duo", "udid": "duo-old"}],
  "'$rt'.iOS-26-0": [{"name": "iPhone Duo", "udid": "duo-new"}]
}' "$runtimes"
expect "a run with an iPhone 16 succeeds" true run named
expect "the iPhone 16 on the newest iOS is launched" true grep -qx "launch sixteen-new com.intrada.native --seed-sample-data" "$XCRUN_LOG"
expect "the Duo is never launched" false grep -Eq "^(install|launch) duo-" "$XCRUN_LOG"
expect "nothing is created when an iPhone 16 exists" false grep -q "^create " "$XCRUN_LOG"

# ── SIM_UDID names the device: no name search, no create ──

fresh udid '{
  "'$rt'.iOS-18-2": [{"name": "iPhone 16", "udid": "sixteen-new"}, {"name": "iPhone 16", "udid": "own-sim"}]
}' "$runtimes"
SIM_UDID=own-sim expect "a run with SIM_UDID succeeds" true run udid
expect "SIM_UDID is the device launched, not the iPhone 16" true grep -qx "launch own-sim com.intrada.native --seed-sample-data" "$XCRUN_LOG"
expect "the shared iPhone 16 is left alone" false grep -q "sixteen-new" "$XCRUN_LOG"

# ── A stale SIM_UDID stops with a clear error, not a build failure ──

fresh stale '{
  "'$rt'.iOS-18-2": [{"name": "iPhone 16", "udid": "sixteen-new"}]
}' "$runtimes"
SIM_UDID=gone-sim expect "a run with an unknown SIM_UDID fails" false run stale
expect "an unknown SIM_UDID is named in the error" true grep -q "SIM_UDID gone-sim is not an installed simulator" "$tmp/stderr"
expect "an unknown SIM_UDID launches nothing" false grep -q "^launch " "$XCRUN_LOG"

# ── HOT_RELOAD=1 builds and launches the hot reload app, a plain run never does (#3245) ──

mkdir -p "$tmp/tree/scripts/lib" "$tmp/tree/ios/build/dd-hot/Build/Products/Debug-iphonesimulator/Intrada.app" \
  "$tmp/tree/ios/build/dd-hot/Logs/Build"
cp "$root/scripts/lib/ios-compile-cache.sh" "$tmp/tree/scripts/lib/"
touch "$tmp/tree/ios/build/dd-hot/Logs/Build/one.xcactivitylog"
printf '#!/usr/bin/env bash\necho "$*"\n' >"$tmp/bin/xcodebuild"
chmod +x "$tmp/bin/xcodebuild"
export XCODEBUILD_LOG="$tmp/xcodebuild.log"
one_device='{"'$rt'.iOS-18-2": [{"name": "iPhone 16", "udid": "sixteen-new"}]}'

fresh hot "$one_device" "$runtimes"
REUSE_BUILD="" HOT_RELOAD=1 expect "a hot reload run succeeds" true run hot
expect "a hot reload run builds the hot project in its own folders" true \
  grep -q -- "-project IntradaHot.xcodeproj .*-derivedDataPath build/dd-hot .*-clonedSourcePackagesDirPath build/spm-hot " "$XCODEBUILD_LOG"
expect "a hot reload build leaves the compilation cache off" false grep -q "COMPILATION_CACHE" "$XCODEBUILD_LOG"
expect "a hot reload run installs the hot app" true grep -q "^install .*build/dd-hot/" "$XCRUN_LOG"
expect "a hot reload run watches this worktree's ios folder only" true grep -Eq "^watching $tmp/tree/ios$|^watching /private$tmp/tree/ios$" "$XCRUN_LOG"

fresh plain "$one_device" "$runtimes"
REUSE_BUILD="" expect "a plain run succeeds" true run plain
expect "a plain run builds the normal project in the shared folders" true \
  grep -q -- "-project Intrada.xcodeproj .*-derivedDataPath build/dd .*-clonedSourcePackagesDirPath build/spm .*COMPILATION_CACHE_ENABLE_CACHING=YES" "$XCODEBUILD_LOG"
expect "a plain run never installs the hot app" false grep -q "dd-hot" "$XCRUN_LOG"
expect "a plain run watches nothing" true grep -qx "watching nothing" "$XCRUN_LOG"

# ── SIM_WORKTREE=1 in the ios-run recipe, run with stubbed tools ──

mkdir -p "$tmp/rtree/scripts" "$tmp/rtree/ios" "$tmp/rbin"
printf '#!/usr/bin/env bash\necho "xcodegen $*"\n' >"$tmp/rbin/xcodegen"
cat >"$tmp/rbin/just" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  _ios-test-sim-udid) printf '%s' "${STUB_WT_UDID:-}" ;;
  _ios-test-sim-name) echo "wt-sim" ;;
esac
EOF
cat >"$tmp/rtree/scripts/ios-sim-device.sh" <<'EOF'
#!/usr/bin/env bash
[ -z "${STUB_DEVICE_FAIL:-}" ] || exit 1
echo "made-sim"
EOF
cat >"$tmp/rtree/scripts/ios-run-sim.sh" <<'EOF'
#!/usr/bin/env bash
echo "SIM_UDID=${SIM_UDID:-unset}"
echo "SIM_DEVICE=${SIM_DEVICE:-unset}"
EOF
cat >"$tmp/rtree/scripts/ios-sim-live.sh" <<'EOF'
#!/usr/bin/env bash
[ -z "${STUB_LIVE_FAIL:-}" ] || exit 1
echo "live-sim"
EOF
printf '#!/usr/bin/env bash\necho live-name\n' >"$tmp/rtree/scripts/ios-sim-name.sh"
chmod +x "$tmp/rbin/xcodegen" "$tmp/rbin/just"
cp "$root/scripts/ios-sim-lock.sh" "$tmp/rtree/scripts/"
real_just="$(command -v just)"
(cd "$root" && "$real_just" --show ios-run) | sed -n '/^ *#!/,$p' >"$tmp/recipe.sh"
rrun() { (cd "$tmp/rtree" && PATH="$tmp/rbin:$PATH" bash "$tmp/recipe.sh") >"$tmp/stdout" 2>"$tmp/stderr"; }

expect "the recipe body was extracted" true test -s "$tmp/recipe.sh"
expect "the recipe runs without SIM_WORKTREE" true rrun
expect "without SIM_WORKTREE no SIM_UDID is set" true grep -qx "SIM_UDID=unset" "$tmp/stdout"
expect "a plain recipe run generates the normal project" true grep -qx "xcodegen generate --use-cache" "$tmp/stdout"
HOT_RELOAD=1 rrun
expect "a hot reload recipe run generates only the hot project" true \
  test "$(grep '^xcodegen' "$tmp/stdout")" = "xcodegen generate --spec hot-reload.yml"
SIM_WORKTREE=1 STUB_WT_UDID=existing-wt rrun
expect "SIM_WORKTREE=1 uses the worktree's existing simulator" true grep -qx "SIM_UDID=existing-wt" "$tmp/stdout"
SIM_WORKTREE=1 rrun
expect "SIM_WORKTREE=1 creates one when none exists" true grep -qx "SIM_UDID=made-sim" "$tmp/stdout"
SIM_WORKTREE=1 STUB_DEVICE_FAIL=1 expect "a failed create stops the recipe" false rrun
expect "a failed create says what failed" true grep -q "could not create this worktree's test simulator" "$tmp/stderr"
SIM_WORKTREE=live rrun
expect "SIM_WORKTREE=live runs on the live simulator" true grep -qx "SIM_UDID=live-sim" "$tmp/stdout"
expect "SIM_WORKTREE=live asks for the iPhone 17" true grep -qx "SIM_DEVICE=iPhone 17" "$tmp/stdout"
SIM_WORKTREE=1 rrun
expect "SIM_WORKTREE=1 leaves the device unset" true grep -qx "SIM_DEVICE=unset" "$tmp/stdout"
SIM_WORKTREE=live STUB_LIVE_FAIL=1 expect "a failed live create stops the recipe" false rrun
expect "a failed live create says what failed" true grep -q "could not make this worktree's live simulator" "$tmp/stderr"

# ── SIM_WORKTREE=1 resets the idle marker and starts a fresh idle watcher (#3088) ──

cat >"$tmp/rtree/scripts/ios-sim-idle-shutdown.sh" <<'EOF'
#!/usr/bin/env bash
echo "$1 $2" >>"$IDLE_LOG"
EOF
export IDLE_LOG="$tmp/idle.log"
marker="$tmp/rtree/ios/build/.sim-last-run"
rm -f "$marker" "$IDLE_LOG"
rrun
expect "without SIM_WORKTREE the marker is untouched" false test -e "$marker"
expect "without SIM_WORKTREE no idle watcher starts" false test -e "$IDLE_LOG"
echo 1 >"$marker"
SIM_WORKTREE=1 STUB_WT_UDID=existing-wt rrun
sleep 1
expect "SIM_WORKTREE=1 refreshes the idle marker" false grep -qx 1 "$marker"
expect "SIM_WORKTREE=1 starts an idle watcher for its simulator" true grep -qx "existing-wt ios/build/.sim-last-run" "$IDLE_LOG"

# ── Only a Duo exists: an iPhone 16 is made on the newest iOS ──

fresh duo-only '{
  "'$rt'.iOS-26-0": [{"name": "iPhone Duo", "udid": "duo-new"}]
}' "$runtimes"
expect "a run with only a Duo succeeds" true run duo-only
expect "an iPhone 16 is created on the newest iOS, not a watchOS" true \
  grep -qx "create iPhone 16 iPhone 16 $rt.iOS-18-10" "$XCRUN_LOG"
expect "the created device is launched" true grep -qx "launch created-iOS-18-10 com.intrada.native --seed-sample-data" "$XCRUN_LOG"
expect "the created device is screenshotted" true test -f "$tmp/shot-duo-only.png"
expect "the Duo is never launched" false grep -Eq "^(install|launch) duo-" "$XCRUN_LOG"

# ── Two runtimes share a version, one only for a newer iPhone (#2984) ──

split_runtimes='[
  {"identifier": "'$rt'.iOS-26-5", "platform": "iOS", "version": "26.5", '"$i16"'},
  {"identifier": "'$rt'.iOS-27-2", "platform": "iOS", "version": "27.2", '"$i16"'},
  {"identifier": "'$rt'.iOS-27-2-iPhone19-4", "platform": "iOS", "version": "27.2",
   "supportedDeviceTypes": [{"name": "iPhone 19"}]}
]'
fresh split '{}' "$split_runtimes"
expect "a run with a device-only runtime succeeds" true run split
expect "the iPhone 16 is made on the general runtime, not the device-only one" true \
  grep -qx "create iPhone 16 iPhone 16 $rt.iOS-27-2" "$XCRUN_LOG"

# ── The pinned CI runtime wins when it is installed ──

fresh pinned '{}' "$split_runtimes"
export SELFHOSTED_IOS_RUNTIME=26.5
expect "a run with a pinned runtime succeeds" true run pinned
expect "the iPhone 16 is made on the pinned runtime" true \
  grep -qx "create iPhone 16 iPhone 16 $rt.iOS-26-5" "$XCRUN_LOG"

fresh pin-missing '{}' "$split_runtimes"
export SELFHOSTED_IOS_RUNTIME=25.0
expect "a run whose pin is not installed succeeds" true run pin-missing
expect "a missing pin falls back to the newest that fits" true \
  grep -qx "create iPhone 16 iPhone 16 $rt.iOS-27-2" "$XCRUN_LOG"
unset SELFHOSTED_IOS_RUNTIME

# ── Nothing can be made: the run stops and says so ──

fresh no-runtime '{
  "'$rt'.iOS-26-0": [{"name": "iPhone Duo", "udid": "duo-new"}]
}' '[{"identifier": "'$rt'.watchOS-27-0", "platform": "watchOS", "version": "27.0"}]'
expect "a run with no iOS runtime fails" false run no-runtime
expect "no iOS runtime says none could be made" true grep -q "none could be made" "$tmp/stderr"
expect "no iOS runtime launches nothing" false grep -q "^launch " "$XCRUN_LOG"

fresh create-fails '{
  "'$rt'.iOS-26-0": [{"name": "iPhone Duo", "udid": "duo-new"}]
}' "$runtimes"
export STUB_FAIL_CREATE=1
expect "a run whose create fails fails" false run create-fails
unset STUB_FAIL_CREATE
expect "a failed create says none could be made" true grep -q "none could be made" "$tmp/stderr"
expect "a failed create shows simctl's own error" true grep -q "stub simctl: create refused" "$tmp/stderr"
expect "a failed create launches nothing" false grep -q "^launch " "$XCRUN_LOG"

echo "ios-run-sim-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
