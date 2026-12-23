#!/usr/bin/env python3
"""Splits tests across simulators by their last measured duration, and records
those durations from a result bundle for the next run.

    ios-ui-shards.py classes LISTING
        Each Target/Class/test in xcodebuild's `-enumerate-tests` JSON, once.
    ios-ui-shards.py count LISTING
        How many tests that listing enables.
    ios-ui-shards.py plan SHARDS SECONDS_FILE < tests
        One line per simulator: its `-only-testing:` flags, or empty.
    ios-ui-shards.py record BUNDLE SECONDS_FILE
        Adds each test's duration in BUNDLE to SECONDS_FILE and prints them,
        longest first.
    ios-ui-shards.py once BUNDLE...
        Fails, naming them, when a test ran on more than one simulator.
    ios-ui-shards.py matched BUNDLE FLAG...
        Fails, naming them, when an `-only-testing:` flag matched no test: a run
        of several names passes on the ones that did match.

xcodebuild's own clones took 60 to 86s to run their first test and one of six
never started, so the CI gate runs one xcodebuild per booted simulator instead
and does the dealing itself (#2269). A single test is the unit (#3251), so
each must launch the app itself and lean on no other test. Longest first onto
the least loaded simulator; a test with no measurement counts as the median of
those with one, so a new test neither jumps the queue nor hides at the end."""

import json
import statistics
import subprocess
import sys

# Only used when no test is measured, so any equal weight deals them evenly.
UNMEASURED = 1.0


def read_seconds(path):
    seconds = {}
    try:
        with open(path) as f:
            for line in f:
                name, _, value = line.rstrip("\n").partition("\t")
                try:
                    seconds[name] = float(value)
                except ValueError:
                    continue
    except FileNotFoundError:
        pass
    return seconds


def plan(shards, seconds, tests):
    # The listing puts brackets on an XCTest method, the result bundle does not.
    # A Target/Class total from before #3251 matches no test, so it is ignored.
    measured = {t: seconds.get(t, seconds.get(t.removesuffix("()"))) for t in tests}
    known = [s for s in measured.values() if s is not None]
    default = statistics.median(known) if known else UNMEASURED
    weight = {t: default if s is None else s for t, s in measured.items()}
    load = [0.0] * shards
    dealt = [[] for _ in range(shards)]
    for t in sorted(weight, key=lambda t: (-weight[t], t)):
        i = min(range(shards), key=lambda i: (load[i], i))
        load[i] += weight[t]
        dealt[i].append(t)
    return dealt


def enabled(listing):
    found = []

    def walk(node):
        if isinstance(node, dict):
            found.extend(t.get("identifier", "") for t in node.get("enabledTests", []))
            for value in node.values():
                walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(listing)
    return found


def tests_to_deal(listing):
    return list(dict.fromkeys(test for test in enabled(listing) if "/" in test))


def cases(tests):
    """Seconds, or None, per Target/Class/test in a bundle's tests."""
    found = {}

    def walk(node):
        if node.get("nodeType") == "Test Case":
            parts = node.get("nodeIdentifierURL", "").split("/")
            if len(parts) >= 6:
                found["/".join(parts[4:])] = node.get("durationInSeconds")
            return
        for child in node.get("children", []):
            walk(child)

    for root in tests.get("testNodes", []):
        walk(root)
    return found


def read_bundle(bundle):
    return json.loads(
        subprocess.run(
            ["xcrun", "xcresulttool", "get", "test-results", "tests", "--path", bundle],
            check=True,
            capture_output=True,
            text=True,
        ).stdout
    )


def ran_twice(bundles):
    ran = [test for bundle in bundles for test in cases(read_bundle(bundle))]
    return sorted({test for test in ran if ran.count(test) > 1})


def unmatched(bundle, flags):
    names = [f.partition(":")[2] for f in flags if f.startswith("-only-testing:")]
    if not names:
        return []
    ran = [test.removesuffix("()") + "/" for test in cases(read_bundle(bundle))]
    return [n for n in names if not any(t.startswith(n.removesuffix("()") + "/") for t in ran)]


def record(bundle, path):
    measured = {t: s for t, s in cases(read_bundle(bundle)).items() if s is not None}
    for name, taken in sorted(measured.items(), key=lambda item: (-item[1], item[0])):
        print(f"  {taken:6.1f}s  {name}")
    seconds = read_seconds(path)
    seconds.update(measured)
    with open(path, "w") as f:
        for name in sorted(seconds):
            f.write(f"{name}\t{seconds[name]:.1f}\n")


def complain(names, why):
    for name in names:
        print(f"✗ {name} {why}", file=sys.stderr)
    return 1 if names else 0


def main(argv):
    if len(argv) == 3 and argv[1] in ("classes", "count"):
        with open(argv[2]) as f:
            listing = json.load(f)
        if argv[1] == "count":
            print(len(enabled(listing)))
        else:
            for test in tests_to_deal(listing):
                print(test)
        return 0
    if len(argv) == 4 and argv[1] == "plan":
        names = [line.strip() for line in sys.stdin if line.strip()]
        for shard in plan(int(argv[2]), read_seconds(argv[3]), names):
            print(" ".join(f"-only-testing:{test}" for test in shard))
        return 0
    if len(argv) == 4 and argv[1] == "record":
        record(argv[2], argv[3])
        return 0
    if len(argv) >= 2 and argv[1] == "once":
        return complain(ran_twice(argv[2:]), "ran on more than one simulator")
    if len(argv) >= 3 and argv[1] == "matched":
        return complain(unmatched(argv[2], argv[3:]), "matched no test")
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
