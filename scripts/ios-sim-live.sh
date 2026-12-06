#!/usr/bin/env bash
# Prints the UDID of a worktree's live-check simulator, making it on first use:
# an iPhone 17 on the newest iOS runtime, which must be 27 for Xcode's tap tools (#3166).
#
# Usage: bash scripts/ios-sim-live.sh <device-name>
set -euo pipefail

name="${1:?usage: ios-sim-live.sh <device-name>}"
device="iPhone 17"

need_27() {
    python3 -c '
import re, sys
m = re.search(r"iOS-(\d+)", sys.argv[1])
sys.exit(0 if m and int(m.group(1)) >= 27 else 1)
' "$1" || {
        echo "✗ needs iOS 27 for Xcode's tap tools, found $1 (Xcode → Settings → Platforms)" >&2
        exit 1
    }
}

found="$(xcrun simctl list devices --json | python3 -c '
import json, sys
name = sys.argv[1]
for rt, group in json.load(sys.stdin)["devices"].items():
    for d in group:
        if d["name"] == name and d.get("isAvailable", True):
            print(d["udid"], rt)
            sys.exit()
' "$name")"
if [ -n "$found" ]; then
    need_27 "${found#* }"
    echo "${found%% *}"
    exit 0
fi

runtime="$(xcrun simctl list runtimes available --json | python3 -c '
import json, sys
want = sys.argv[1]
ios = [r for r in json.load(sys.stdin)["runtimes"]
       if r.get("platform") == "iOS"
       and any(d.get("name") == want for d in r.get("supportedDeviceTypes", []))]
ios.sort(key=lambda r: ([int(p) for p in r["version"].split(".")], r["identifier"]))
print(ios[-1]["identifier"] if ios else "")
' "$device")"
[ -n "$runtime" ] || { echo "✗ no iOS runtime supports $device (Xcode → Settings → Platforms)" >&2; exit 1; }
need_27 "$runtime"
echo "… making the live simulator $name on $runtime" >&2
xcrun simctl create "$name" "$device" "$runtime"
