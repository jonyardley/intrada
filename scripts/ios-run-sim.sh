#!/usr/bin/env bash
# Build the native iOS app, launch it on a simulator, and screenshot.
# Assumes the Xcode project + generated packages already exist (the `ios-run`
# just recipe runs `_ios-sync` + xcodegen first). Reused by CI in A5.
#
# Usage: scripts/ios-run-sim.sh [screenshot-path], or SCREENSHOT=<path>, so the
# QA agent keeps each worktree's shot apart (#2820).
set -euo pipefail

cd "$(dirname "$0")/../ios"

APP_ID="com.intrada.native"
PROJECT="Intrada.xcodeproj"
DD="build/dd"
SPM="build/spm"
XCODEBUILD_LOG="${XCODEBUILD_LOG:-/tmp/ios-build.log}"
# HOT_RELOAD=1 (`just ios-hot`) builds the InjectionLite project in folders of
# its own. The compilation cache is off because InjectionLite skips a compile
# command that carries a cache reference (#3245).
if [ "${HOT_RELOAD:-}" = "1" ]; then
    PROJECT="IntradaHot.xcodeproj"
    DD="build/dd-hot"
    SPM="build/spm-hot"
    export INTRADA_XCODE_CACHE=0
fi
SHOT="${1:-${SCREENSHOT:-/tmp/intrada-native.png}}"
mkdir -p "$(dirname "$SHOT")"

# Pick a simulator deterministically (the old `devs[-1]` depended on JSON
# ordering, so device/arch drifted between machines, #854): the device named
# SIM_DEVICE on the highest installed iOS, stable udid tie-break. With none of
# that name, create one rather than take any iPhone: on GitHub's Mac that
# fallback took a two-screen iPhone Duo, whose screenshot fails (#2747).
SIM_DEVICE="${SIM_DEVICE:-iPhone 16}"
# SIM_UDID names the device outright (`SIM_WORKTREE=1 just ios-run` passes the
# worktree's own test simulator), so the name search below is skipped.
UDID="${SIM_UDID:-}"
if [ -n "$UDID" ] && ! grep -qF "$UDID" <<<"$(xcrun simctl list devices available)"; then
    echo "✗ SIM_UDID $UDID is not an installed simulator (stale? see: xcrun simctl list devices)" >&2
    exit 1
fi
[ -n "$UDID" ] || UDID=$(xcrun simctl list devices available --json | python3 -c "
import json, re, sys
want = sys.argv[1]
runtimes = json.load(sys.stdin)['devices']
def ver(key):
    m = re.search(r'iOS-(\d+)-(\d+)', key)
    return (int(m.group(1)), int(m.group(2))) if m else (-1, -1)
cands = [
    (ver(key), dev['udid'])
    for key, devices in runtimes.items() if 'iOS' in key
    for dev in devices if dev['name'] == want
]
print(max(cands)[1] if cands else '')
" "$SIM_DEVICE")
# Only a runtime that supports SIM_DEVICE will do: Xcode 27.2 adds a runtime
# for one new iPhone alone, with the same version as the general one, and a
# create on it fails as "Incompatible device" (#2984). The pinned CI runtime,
# SELFHOSTED_IOS_RUNTIME, wins when set and installed; otherwise the newest.
if [ -z "$UDID" ]; then
    RUNTIME=$(xcrun simctl list runtimes available --json | python3 -c "
import json, sys
want, pin = sys.argv[1], sys.argv[2]
ios = [
    r for r in json.load(sys.stdin)['runtimes']
    if r.get('platform') == 'iOS'
    and any(d.get('name') == want for d in r.get('supportedDeviceTypes', []))
]
pinned = [r for r in ios if pin and r['version'] == pin]
ios = pinned or ios
ios.sort(key=lambda r: ([int(p) for p in r['version'].split('.')], r['identifier']))
print(ios[-1]['identifier'] if ios else '')
" "$SIM_DEVICE" "${SELFHOSTED_IOS_RUNTIME:-}")
    if [ -z "$RUNTIME" ] || ! UDID=$(xcrun simctl create "$SIM_DEVICE" "$SIM_DEVICE" "$RUNTIME"); then
        echo "✗ No $SIM_DEVICE simulator, and none could be made (Xcode → Settings → Platforms → iOS)" >&2
        exit 1
    fi
    echo "… created the simulator $SIM_DEVICE on $RUNTIME"
fi

# REUSE_BUILD=1 reuses an existing build/dd .app (e.g. CI, right after the
# snapshot-test step already built it), so it skips a second xcodebuild. Local
# `just ios-run` leaves it unset and always runs xcodebuild.
if [ -z "${REUSE_BUILD:-}" ]; then
    echo "building…"
    # Same package folder and index setting as `_ios-build-for-testing` in the
    # justfile, so a run after a test build reuses its Swift instead of
    # recompiling it (#2733). Compilation caching too, for the same reason (#2926).
    # shellcheck source=lib/ios-compile-cache.sh
    source ../scripts/lib/ios-compile-cache.sh
    ios_compile_cache_args
    xcodebuild -project "$PROJECT" -scheme Intrada -sdk iphonesimulator \
        -destination "id=$UDID" -derivedDataPath "$DD" -configuration Debug \
        -clonedSourcePackagesDirPath "$SPM" \
        build COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGNING_ALLOWED=NO \
        ${IOS_COMPILE_CACHE_ARGS[@]+"${IOS_COMPILE_CACHE_ARGS[@]}"} >"$XCODEBUILD_LOG" 2>&1 || {
        echo "✗ build failed:" >&2
        grep -E "error:" "$XCODEBUILD_LOG" | tail -20 >&2
        exit 1
    }
fi

# Locked after the build, which needs no booted device: a boot and launch here
# load the machine another session's UI tests are running on (#1923).
# shellcheck source=ios-sim-lock.sh
source ../scripts/ios-sim-lock.sh
ios_sim_lock_acquire
trap ios_sim_lock_release EXIT

# Wait for the boot to finish: an install landing while SpringBoard is still
# starting leaves the app refusing every launch as "Busy" (#1648).
ios_sim_boot_wait "$UDID" "$SIM_DEVICE"

APP=$(find "$DD/Build/Products" -name "Intrada.app" -type d | head -1)
[ -n "$APP" ] || { echo "✗ no Intrada.app in $DD (build first)" >&2; exit 1; }
xcrun simctl install "$UDID" "$APP"
# Seed the core's demo dataset so the screenshot shows a populated app.
# Override with SEED=0 to launch against the empty/real-data state.
LAUNCH_ARGS=()
[ "${SEED:-1}" = "1" ] && LAUNCH_ARGS+=(--seed-sample-data)
# Watch this worktree's app sources only: a save elsewhere (another worktree, a
# test, a package checkout) would queue ahead of a real edit (#3245). Naming
# the build log up front stops InjectionLite adding ~/Library to look for it.
LAUNCH_OPTS=()
if [ "${HOT_RELOAD:-}" = "1" ]; then
    HOT_LOG="$PWD/$DD/hot-reload.log"
    : >"$HOT_LOG"
    BUILD_LOG=$(find "$PWD/$DD/Logs/Build" -name '*.xcactivitylog' -print -quit)
    LAUNCH_ARGS+=(-HotReloadingBuildLogsDir "$BUILD_LOG")
    LAUNCH_OPTS+=(--terminate-running-process "--stdout=$HOT_LOG" "--stderr=$HOT_LOG")
    export SIMCTL_CHILD_INJECTION_DIRECTORIES="$PWD/Intrada"
    # Its command cache in /tmp outlives a rebuild, so read the build log instead.
    export SIMCTL_CHILD_NO_CACHING=1
fi
# `${arr[@]+...}` guards the empty-array case under `set -u` on bash 3.2 (macOS).
xcrun simctl launch ${LAUNCH_OPTS[@]+"${LAUNCH_OPTS[@]}"} "$UDID" "$APP_ID" "${LAUNCH_ARGS[@]+"${LAUNCH_ARGS[@]}"}" >/dev/null
sleep 3
xcrun simctl io "$UDID" screenshot "$SHOT" >/dev/null
echo "✓ launched on $UDID — screenshot: $SHOT"
[ -z "${HOT_LOG:-}" ] || echo "✓ hot reload is on; if a save does not show, read ios/${HOT_LOG#"$PWD/"}"
