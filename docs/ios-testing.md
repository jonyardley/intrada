# Testing the native iOS app on the simulator

Owner: Jon. Last checked against the code on 16 Dec 2026.

How to build, run, snapshot-test and UI-test the SwiftUI app (`ios/`) on the
iOS Simulator, the tools an agent uses to do it, and the host gotchas that
waste the most time.

## The tooling

The `just` recipes build, run, screenshot and test (`just --list`, iOS group),
regenerating bindings when the core changed.

- `just ios-test`: the fast tier, unit and snapshot; the check before pushing.
- `just ios-test-class <Class>...`: one or more unit or snapshot classes, or
  Swift Testing suites by type name, for checking a change in seconds; a name
  that matches nothing fails.
- `just ios-test-ui-class <Class>...`: one or more UI classes, shared across up
  to three simulators. Name them all in one command (#3268); which ones to run,
  and when, is in the `intrada-shipping` skill.
- `just ios-test-full`: every XCUITest on three simulators, about four minutes;
  not in `/intrada-ship`, since CI runs them on every PR (#2114).

One simulator per session, for both routes below: two sessions on one simulator
replace each other's app.

### Xcode's tool server (first choice)

Xcode 27 serves its tools over MCP with `xcrun mcpbridge`, headless, registered
in `.mcp.json` as `xcode`. Agents use it to tap, swipe and type in the running
app (`DeviceInteraction*`), to render one `#Preview` (`RenderPreview`), and to
search Apple's docs (`DocumentationSearch`).

Its build, run, test, debugger and editing tools are denied in
`.claude/settings.json`: the `just` recipes own builds and tests, and xcodegen
regenerates the project from `ios/project.yml`.

The flow:

1. `SIM_WORKTREE=live just ios-run` launches on this worktree's own iPhone 17 on
   iOS 27 (`intrada-live-<worktree>`, made once and reused, shut down 10 minutes
   after the last run; the sweep deletes it with the worktree). Note the UDID
   on its `launched on <UDID>` line.
2. The first time in a worktree, `XcodeOpenWorkspace` on that worktree's
   `ios/Intrada.xcodeproj` (absolute path).
3. `DeviceInteractionStartSession` with that UDID as `deviceIdentifier`.
4. `DeviceInteractionSynthesize` with an empty `interactionCommand` captures;
   tap the element's `hitPoint` from the hierarchy file (`t X Y`), never a
   guessed position. Swipe `t X1 Y1 f X2 Y2 0.3`; type `sender keyboard kbd
   TEXT`, last in the chain. Read each capture to confirm the step landed.
5. `DeviceInteractionEndSession` when done (an open session keeps the device
   busy), then `XcodeCloseWorkspace`.

The device tools need an iOS 27 simulator; tests stay on iPhone 16 / iOS 26.5.
Xcode asks Jon to approve each agent once per folder, so a new worktree asks
again. `RenderPreview` takes paths relative to `ios/`
(`Intrada/Views/Screens/LibraryScreen.swift`).

### Orca's emulator (the fallback)

Inside Orca, `orca emulator` taps and reads the running app with no Xcode
workspace and no per-worktree approval. Use it when Xcode's tools are unavailable.

1. `SIM_WORKTREE=1 just ios-run` launches on this worktree's own test
   simulator; note the UDID on its `launched on <UDID>` line. Without
   `SIM_WORKTREE`, it uses the shared iPhone 16. Its screenshot goes to
   `/tmp/intrada-native.png` in every worktree, so two sessions at once pass
   their own path: `SCREENSHOT=<path> just ios-run`.
   The simulator is shut down 10 minutes after the last `ios-run`; rerun it to extend that.
2. `orca emulator attach <UDID> --json`.
3. `orca emulator ax --json` lists the elements. Frames run 0 to 1 across the
   screen: tap `x + width/2`, `y + height/2` with `orca emulator tap X Y`.
4. For a picture, `xcrun simctl io <UDID> screenshot <path>`; Orca has no
   screenshot verb.
   A live check on any animation uses `just ios-record` (`just ios-record fresh` reinstalls first)
   and reads its contact sheet, one frame every 0.1 s, in `build/recordings/`.
   The arguments run in order: `just ios-record <fresh|no> <seconds, default 8>`. After `fresh`,
   the recorded relaunch still shows the first-launch animation, since the welcome and its
   opening animation play on every launch until the welcome is dismissed.
5. `orca emulator kill` when done.

For a clean run, `xcrun simctl uninstall <UDID> com.intrada.native` before step
1 so the seed is fresh. Ending and saving a practice session in the app wipes
the seeded keys, so leave it running and kill the emulator. A Practice row
holds one key per 3 minutes (a 10 minute Major Scales has three), so keep the
seeded 10 minutes for a multi-key check (#3102).

Xcode's Device Hub open on the same simulator makes Orca drop input.

### Jumping the clock (Debug builds only)

To see a key run over its time without waiting (#3128), launch with the
`--clock-jump` flag, then jump a running app forward as often as you like, in
seconds from 1 to 86400:

```bash
xcrun simctl launch --terminate-running-process <UDID> com.intrada.native --seed-sample-data --clock-jump
just ios-clock-jump <UDID> 240
```

In T3 Code, launch with the device tool's `open com.intrada.native --relaunch
--launch-args --seed-sample-data --launch-args --clock-jump` instead. The player shows the jump at its next tick, within a second.

- **Moves:** the player's timers, ring and strip, and the time on every session
  event, so the saved plays are longer too.
- **Stays real:** animations, the click and its beat dots, photo ids, and the
  core's own clock, which stamps library edits and decides which day is today.
  Avoid a jump past midnight: that practice counts for tomorrow.
- **Send one jump at a time, with the app on screen.** Sent close together, or
  while the app is in the background, jumps can merge or land too late.
- It only goes forward, and a relaunch puts it back to real time. End or
  discard the practice first: one resumed after the relaunch still holds jumped
  times, so its clock sits still or loses the jump. Without the flag, or in a
  Release build, a jump does nothing.

## Snapshot tests (the per-PR UI regression gate)

References live in `ios/IntradaTests/__Snapshots__/**`, recorded on
**iPhone 16 / iOS 26.5** to match CI (see `.claude/rules/ios-quality.md`).
`just ios-snapshots-record <filter>...` re-records, optimises and checks; name
every class in one command. Re-record after any intentional UI change; delete a
test and you delete its PNG, since orphans fail CI. Optimise before committing
or **Snapshot Hygiene** fails.

- **Find every reference by search before deleting any.** Grep every snapshot
  test file for each changed view, split views included: deleting classes by
  guess missed two split view references (#2793).
- **No Xcode tools means no preview.** A design option gets its picture from one
  snapshot test and `just ios-snapshots-record <Class>`, about 70 seconds cold
  and 20 warm, since `RenderPreview` needs Xcode's tool server (#2931).

## UI tests (gesture and interaction, what snapshots cannot cover)

`ios/IntradaUITests/` and the live check drive the running app, seeded with the
demo set through `--seed-sample-data` (`crates/intrada-core/src/sample.rs`).
The checker agent picks a seeded item that fits each check before typing new
data, because simulator taps can miss form fields (#3099). It holds each key
and item for 10 seconds, since anything under 5 is dropped as a stray tap, and
before judging it confirms the screen shows the branch's change, rerunning
`just ios-run` once if it shows main's, because sessions share the simulator.
Use a UI test, not a snapshot, to prove an
interaction works: a snapshot cannot catch a gesture that never fired.

- **`waitForExistence` is ours here.** Apple's pauses about a second before its
  first look; `WaitForElement.swift` replaces it in this target with one that
  looks at once (#3268).
- **Tap through `control`**, which waits for the button to hold still. A tap 40 ms after a button appeared was lost (#3268).
- **Start from `openEmptyBuilder`** when a test needs an empty session.

## Host gotchas (these eat hours)

- **Quit Xcode before a test run.** `Pseudo Terminal Setup Error / Device not
  configured` is almost always Xcode.app holding the simulator (a headless tool
  server workspace does not count).
- **A UI test failing on launch while unit tests pass is the host.** Restart
  `CoreSimulatorService`, which is global: read the worktrees rules first.
- **Stale bindings after a rebase** onto core changes show as `extra argument`
  or `cannot find type` errors. Run `just ios-gen`.
- **Trust the counts line.** The recipes print `✓ N passed, M failed, K
  skipped` and fail on zero passed (#1536); the result bundle under
  `ios/build/dd/Logs/Test/` holds the rest.
- **`IDERunDestination: Supported platforms ... is empty` is noise.**
- **A raw `xcodebuild test` needs `CODE_SIGNING_ALLOWED=NO`**, or both test
  targets fail to sign (#1537).
- **Prove a build setting override by its effect.** xcodebuild accepts an
  unknown setting without a word, so a clean exit proves nothing; look for
  what it should change, such as the cache folder filling (#2926).

## Running alongside another checkout (worktrees)

Worktrees are isolated on disk, build output and bindings included. **`just
worktree-new <name>`** (see [`worktrees.md`](worktrees.md)) creates a
worktree off fresh `origin/main`, its name with no slashes since `just
worktree-rm` finds a worktree by its folder name, which a name with a slash
never equals. It reflinks `ios/generated/` and
`ios/build/spm/`, never build folders (#2191). A copied `ios/generated` for
another core revision is regenerated by the recipes but not by an Xcode build;
a phone build after `just ios-test` fails until `just ios` restores all three
slices (#2181). It refuses a `<name>` that sanitises to an existing worktree's
simulator name: `foo.1` and `foo-1` would share one.

**The simulator is shared.** `CoreSimulatorService` is one per macOS login, so
restarting it, `simctl shutdown all` or `simctl erase|delete` hits every
checkout.

- **Test runs serialise on app launch, whatever device they name** (#1621).
  Each worktree tests on its own `intrada-test-26-5-<worktree-basename>`, but
  two runs launching at once still fail with `Busy ("Application failed
  preflight checks")`. Run suites one after another; the isolation holds for
  editing and building, not for test launch.
- **A worktree's simulator is cloned from a template** (#1904); delete
  `intrada-template-iPhone-16-iOS26-5` and the next worktree rebuilds it.
- **Leftover simulators are swept** when `just worktree-new` runs, or on demand
  with `just sim-sweep` (`--dry-run` lists first): a shut-down `intrada-test-*` or
  `intrada-live-*` device with no registered worktree is deleted, never a booted one or a
  template. A worktree whose folder is missing still counts as registered.
- **Two runs in the same checkout are not safe** (#1192). The recipes refuse to
  start when another `xcodebuild` or `XCTestAgent` is live against this
  checkout, and warn when `crates/` has uncommitted changes.
- **Only touch simulators you created**: ad hoc work gets one named
  `snap-$(basename "$PWD")`, targeted by UDID.
- **A simulator that failed a launch can fail unrelated snapshots** (#1480):
  `just ios-test-sim-clean`, then re-run.
- **Check before any global operation**; if anything is live that you did not
  start, stop and ask:
  ```bash
  xcrun simctl list devices | grep Booted
  pgrep -fl 'xcodebuild|XCTestAgent'
  pgrep -x Xcode
  ```

## CI

`.github/workflows/ci.yml` runs **Native iOS: self-hosted gate** on the
self-hosted Mac for every same-repo PR and push to main whose native paths
changed (#1577, #2113): build, then unit and snapshot, then UI. It reports into
**Native iOS (build + test)**, the required check, with **Snapshot Hygiene**
alongside. The Release compile guard (#1177) runs on pushes to main only
(#1651). Fork PRs are not supported (#1962), which keeps untrusted code off the
machine.

A tree that already passed on the runner skips the tests and links that run
(#2113); records in `~/.intrada-ci/green-trees/` are pruned after 30 days.

Check a cache rule by listing the refs that wrote its entries, never by reading
the workflow: `save-if` is a rust-cache input, not an `actions/cache` one, which
silently ignores it.

Writing a CI workflow:

- **Escape a comma as `%2C`** in a workflow command property value, or the
  annotation title stops at the comma; assert the escaped string in the test
  (#2876).
- **On the self-hosted Mac, a scheduled job shares the gate's warm
  workspace**, so a default checkout would wipe `target/`. Fetch only what it
  needs into a subfolder with `clean: false` (#2876).
- **A cache saved by a tag run is visible to that tag alone**, so the next tag
  restores only what a run on main saved. Warm a tag-only workflow's caches
  from a dispatch on main (#2917).

## The self-hosted iOS runner

**The machine.** A MacBook Pro M4, `Jons-MacBook-Pro-2.local`, runner
`intrada-m4` (labels `self-hosted, macOS, ARM64, intrada-m4`), lid closed, idle
sleep off. No background load (video wallpaper, Spotlight, #1648) and no local
iOS work on it, which would share its `intrada` simulator.

**Timing a build** on a Mac that also runs another lane or this runner gives
skewed numbers, since both compete for the same cores (#2926). Time builds
only once the other lane's gates and its CI runs are done.

**Offline means queued** for up to 24 hours: check the runner first. After a
reboot someone must log in (FileVault, launchd user agent):
`sudo fdesetup authrestart` over SSH, then Screen Sharing.

**Every branch's UI tests fail at once** (often `kAXErrorAPIDisabled`): the
test simulators have gone bad. Run Runner housekeeping by hand (`gh workflow
run runner-housekeeping.yml`), which erases them in its own job slot (#3131).
The screen is locked by design and the tests pass with it locked.

**Away for longer**, move the gate to GitHub's Xcode 27 Mac: set the repository
variable `IOS_RUNNER` to `hosted` (`gh variable set IOS_RUNNER --body hosted`),
and delete it to come back (`gh variable delete IOS_RUNNER`). A run there takes
longer: the machine starts empty, fetches the iOS 26.5 runtime and runs the UI
tests on one simulator.

```bash
cd ~/actions-runner && ./svc.sh status    # or stop / start
```

The plist carries `KeepAlive`; `svc.sh install` drops it, so re-add it:

```bash
/usr/libexec/PlistBuddy -c "Add :KeepAlive bool true" \
  ~/Library/LaunchAgents/actions.runner.jonyardley-intrada.intrada-m4.plist
cd ~/actions-runner && ./svc.sh stop && ./svc.sh start
```

**The toolchain is local and asserted**: XcodeGen 2.46.0 in `~/.local/bin`
(found through the runner's `.path` file), `cargo-swift` 0.9.0, Rust through
`RUSTUP_TOOLCHAIN`, with the two iOS targets and clippy added each run so a Rust bump
needs nothing done on the Mac. The gate fails when `xcodebuild -version` differs from
`SELFHOSTED_XCODE` in `ci.yml` or the iOS 26.5 runtime is missing (#1905).

**The workspace stays warm**, so each run: `git clean -ffd` without `-x` (a
stray file under `ios/` trips the inputs fingerprint), deletes old result
bundles, uninstalls the app (a leftover crash-recovery blob would satisfy
`SessionRecoveryUITests`) and shuts down booted simulators other than the
test devices.

**Orphaned test helpers are ended before the UI tests** (#3171): a
DTServiceHub whose parent is gone (pid 1) hung every later UI-test listing, so
`scripts/runner-tidy.sh orphans` sends those TERM, waits a few seconds, then
KILL to any left, and never touches one with a live parent. No health check
watches for them: a passing UI-test run leaves its helpers at pid 1 until the
next run, so an age rule would false-alarm on an idle runner. The same step
ends a cancelled run's test xcodebuilds first, before the unit tests too, as
they ignore the cancel and fight the next run on the same simulators (#3180).

**The disk stays clear** (#2983). At the end of every run, pass or fail,
`scripts/runner-tidy.sh` deletes every simulator except the test devices
(`intrada-test-`), the clone template (`intrada-template-`) and main's smoke
device (`iPhone 16`), so a simulator made by hand on this Mac does not survive
the next run. On a push to main it also deletes old iOS runtimes, keeping the
one `SELFHOSTED_IOS_RUNTIME` pins (with its patch releases) and the newest
installed. A pull request never deletes runtimes, since it may change the pin. Runner housekeeping erases
the six test simulators each Monday, since they grow to 5 to 6 GB each, then starts
them again so the next pull request does not wait for them (#3257). The
runner check fails "not your code" below 40 GB free, well before the tests
start failing (they did at 11 GB). Runner housekeeping has no checkout, since
one would share the gate's warm folder, so its steps are inline, never a repo
script.

**Never install into a simulator still booting** (#1648): SpringBoard then
refuses every launch with `Busy`, so the recipes run `simctl bootstatus -b`
first. Evidence: `xcrun simctl spawn <udid> log show --process SpringBoard`.

**The UI step runs on six of the gate's own simulators** (#2269);
`scripts/ios-ui-shards.py` deals single tests across them by last run time.
