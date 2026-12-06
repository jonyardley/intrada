#!/usr/bin/env bash
# Prints the UDID of a worktree's live-check simulator, making it on first use:
# an iPhone 17 on the newest iOS runtime that supports it. Xcode's tap tools
# only drive iOS 27, while the test simulator stays on iOS 26.5 for the
# snapshots (#3166).
#
# Usage: bash scripts/ios-sim-live.sh <device-name>
set -euo pipefail

name="${1:?usage: ios-sim-live.sh <device-name>}"
device="iPhone 17"

udid="$(xcrun simctl list devices --json | python3 -c '
import json, sys
name = sys.argv[1]
for group in json.load(sys.stdin)["devices"].values():
    for d in group:
        if d["name"] == name and d.get("isAvailable", True):
            print(d["udid"])
            sys.exit()
' "$name")"
if [ -n "$udid" ]; then
    echo "$udid"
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
echo "… making the live simulator $name on $runtime" >&2
xcrun simctl create "$name" "$device" "$runtime"
