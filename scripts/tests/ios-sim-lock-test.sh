#!/usr/bin/env bash
# Self-test for scripts/ios-sim-lock.sh and scripts/ios-sim-idle-shutdown.sh: a
# live, a crashed and a mid-acquire lock holder, the idle shutdown holding off
# while a run holds the lock or has run since (#1885), and a boot wait that
# never finishes (#2203). A stub `xcrun` records each shutdown with its time
# and boots as BOOT_MODE says, so no real simulator is touched.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
timer="$root/scripts/ios-sim-idle-shutdown.sh"
udid=ios-sim-lock-test-not-a-device

tmp="$(mktemp -d)"
live_pids=""
trap '{ [ -z "$live_pids" ] || kill $live_pids; wait; } 2>/dev/null; rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat >"$tmp/bin/xcrun" <<'EOF'
#!/usr/bin/env bash
echo "$(date +%s) $*" >>"$XCRUN_LOG"
cat "$IOS_SIM_LOCK_DIR/holder" >>"$XCRUN_LOG.holder" 2>/dev/null || true
if [ "$2" = bootstatus ]; then
  case "${BOOT_MODE:-ok}" in
    hang) echo "$$" >"$BOOT_PID"; exec sleep 60 ;;
    deaf) trap '' TERM; echo "$$" >"$BOOT_PID"; exec sleep 60 ;;
    fail) exit 3 ;;
  esac
fi
EOF
chmod +x "$tmp/bin/xcrun"
export PATH="$tmp/bin:$PATH"

export IOS_SIM_LOCK_DIR="$tmp/lock"
export IOS_SIM_LAST_RUN_MARKER="$tmp/marker"
export IOS_SIM_LOCK_TIMEOUT=0
export IOS_SIM_LOCK_POLL=1
# shellcheck source=../ios-sim-lock.sh
source "$root/scripts/ios-sim-lock.sh"

true &
dead_pid=$!
wait "$dead_pid"
sleep 60 &
live_holder=$!
live_pids="$live_holder"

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

lock_with_pid() {
  rm -rf "$1"
  mkdir "$1"
  [ -z "$2" ] || echo "$2" >"$1/pid"
}

shutdown_time() {
  awk '/simctl shutdown/ { print $1; exit }' "$1" 2>/dev/null
}

wait_for_exit() {
  local waited=0
  while kill -0 "$1" 2>/dev/null && [ "$waited" -lt 20 ]; do
    sleep 1
    waited=$((waited + 1))
  done
}

# ── The lock ──

lock_with_pid "$IOS_SIM_LOCK_DIR" "$live_holder"
expect "a live holder is not stale" false ios_sim_lock_stale
expect "a live holder makes the next run wait, not take it" false ios_sim_lock_acquire
expect "a live holder keeps its lock after a refused acquire" true \
  test "$(cat "$IOS_SIM_LOCK_DIR/pid")" = "$live_holder"

lock_with_pid "$IOS_SIM_LOCK_DIR" "$dead_pid"
expect "a crashed holder is stale" true ios_sim_lock_stale
expect "the next run clears a crashed holder's lock and takes it" true ios_sim_lock_acquire
expect "the run that cleared a crashed holder now holds the lock" true \
  test "$(cat "$IOS_SIM_LOCK_DIR/pid")" = "$$"

lock_with_pid "$IOS_SIM_LOCK_DIR" ""
expect "a holder that has not written its pid yet is not stale" false ios_sim_lock_stale
rm -rf "$IOS_SIM_LOCK_DIR"

expect "a run marks its worktree's sim used while it queues" true \
  bash -c 'rm -f "$1" && . "$2" && ios_sim_lock_acquire_for_run && test -s "$1"' _ \
  "$IOS_SIM_LAST_RUN_MARKER" "$root/scripts/ios-sim-lock.sh"
rm -rf "$IOS_SIM_LOCK_DIR"

# ── The boot wait ──

export XCRUN_LOG="$tmp/boot-xcrun" BOOT_PID="$tmp/boot-pid"
boot_as() { BOOT_MODE="$1" ios_sim_boot_wait "$udid"; }
expect "a boot that finishes passes the wait" true boot_as ok
expect "a boot that fails fails the wait" false boot_as fail

hang_started=$(date +%s)
BOOT_MODE=hang IOS_SIM_BOOT_TIMEOUT=2 ios_sim_boot_wait "$udid" "iPhone 16" 2>"$tmp/boot-err" && hang_status=0 || hang_status=$?
hang_took=$(($(date +%s) - hang_started))
expect "a boot that never finishes fails the wait" true test "$hang_status" -ne 0
expect "a boot that never finishes is given up within the time limit" true test "$hang_took" -le 5
expect "the stuck boot wait is killed, not left running" false kill -0 "$(cat "$BOOT_PID")"
expect "the error names the stuck device" true \
  grep -q "simulator iPhone 16 ($udid) did not finish booting within 2s" "$tmp/boot-err"

deaf_started=$(date +%s)
BOOT_MODE=deaf IOS_SIM_BOOT_TIMEOUT=1 ios_sim_boot_wait "$udid" 2>/dev/null || true
expect "a stuck boot wait that ignores a polite kill is killed anyway" true \
  test $(($(date +%s) - deaf_started)) -le 5

rm -f "$BOOT_PID"
locked_started=$(date +%s)
BOOT_MODE=hang IOS_SIM_BOOT_TIMEOUT=1 bash -c \
  '. "$1" && ios_sim_lock_acquire && trap ios_sim_lock_release EXIT && set -e && ios_sim_boot_wait "$2"' \
  _ "$root/scripts/ios-sim-lock.sh" "$udid" 2>/dev/null || true
expect "a run whose boot never finishes gives the lock up within the time limit" true \
  test $(($(date +%s) - locked_started)) -le 5
expect "a run whose boot never finishes frees the lock for the next" false test -d "$IOS_SIM_LOCK_DIR"

rm -f "$BOOT_PID"
BOOT_MODE=hang bash -c '. "$1" && ios_sim_boot_wait "$2"' _ "$root/scripts/ios-sim-lock.sh" "$udid" &
cancelled=$!
while [ ! -s "$BOOT_PID" ]; do sleep 0.1; done
kill -TERM "$cancelled"
wait "$cancelled" 2>/dev/null || true
expect "a cancelled run takes its boot wait down with it" false kill -0 "$(cat "$BOOT_PID")"

# ── The idle shutdown, five timers side by side ──

old=$(($(date +%s) - 100))
for s in idle held reran released empty; do mkdir "$tmp/$s"; done

echo "$old" >"$tmp/idle/marker"
XCRUN_LOG="$tmp/idle/xcrun" IOS_SIM_LOCK_DIR="$tmp/idle/lock" IOS_SIM_LOCK_TIMEOUT=30 \
  IOS_SIM_IDLE_SHUTDOWN_SECONDS=3 bash "$timer" "$udid $udid-2" "$tmp/idle/marker" &
idle_timer=$!

echo "$old" >"$tmp/held/marker"
lock_with_pid "$tmp/held/lock" "$live_holder"
XCRUN_LOG="$tmp/held/xcrun" IOS_SIM_LOCK_DIR="$tmp/held/lock" IOS_SIM_LOCK_TIMEOUT=30 \
  IOS_SIM_IDLE_SHUTDOWN_SECONDS=3 bash "$timer" "$udid" "$tmp/held/marker" &
held_timer=$!

date +%s >"$tmp/reran/marker"
XCRUN_LOG="$tmp/reran/xcrun" IOS_SIM_LOCK_DIR="$tmp/reran/lock" IOS_SIM_LOCK_TIMEOUT=30 \
  IOS_SIM_IDLE_SHUTDOWN_SECONDS=3 bash "$timer" "$udid" "$tmp/reran/marker" &
reran_timer=$!

: >"$tmp/empty/marker"
empty_started=$(date +%s)
XCRUN_LOG="$tmp/empty/xcrun" IOS_SIM_LOCK_DIR="$tmp/empty/lock" IOS_SIM_LOCK_TIMEOUT=30 \
  IOS_SIM_IDLE_SHUTDOWN_SECONDS=3 bash "$timer" "$udid" "$tmp/empty/marker" &
empty_timer=$!

export XCRUN_LOG="$tmp/released/xcrun" IOS_SIM_LOCK_DIR="$tmp/released/lock"
export IOS_SIM_LAST_RUN_MARKER="$tmp/released/marker" IOS_SIM_IDLE_SHUTDOWN_SECONDS=1
ios_sim_lock_acquire
echo "$old" >"$IOS_SIM_LAST_RUN_MARKER"
ios_sim_lock_release_with_idle_shutdown "$udid"
released_timer=$!
released_marker="$(cat "$IOS_SIM_LAST_RUN_MARKER")"
expect "a released run frees the lock at once" false test -d "$IOS_SIM_LOCK_DIR"
expect "a released run marks its sim used" true test "$released_marker" -gt "$old"

live_pids="$live_pids $idle_timer $held_timer $reran_timer $released_timer $empty_timer"

sleep 1
rerun_at=$(date +%s)
echo "$rerun_at" >"$tmp/reran/marker"
echo "$rerun_at" >"$tmp/empty/marker"
expect "a sleeping idle shutdown does not hold the lock" true \
  env IOS_SIM_LOCK_DIR="$tmp/reran/lock" IOS_SIM_LOCK_TIMEOUT=2 \
  bash -c '. "$1" && ios_sim_lock_acquire && ios_sim_lock_release' _ "$root/scripts/ios-sim-lock.sh"

sleep 1
released_at=$(date +%s)
rm -rf "$tmp/held/lock"

for t in $idle_timer $held_timer $reran_timer $released_timer $empty_timer; do wait_for_exit "$t"; done

expect "an idle sim with the lock free shuts down" true test -n "$(shutdown_time "$tmp/idle/xcrun")"
expect "a run's extra sims shut down with it" true grep -q "simctl shutdown $udid-2" "$tmp/idle/xcrun"
expect "the idle shutdown names itself as the lock holder while it shuts down" true \
  grep -q "^idle shutdown of $udid $udid-2 in .* (pid [0-9]*)$" "$tmp/idle/xcrun.holder"
expect "the idle shutdown releases the lock it took" false test -d "$tmp/idle/lock"
expect "an idle sim waits while another run holds the lock" true \
  test "$(shutdown_time "$tmp/held/xcrun")" -ge "$released_at"
expect "a run since the timer started restarts the idle clock" true \
  test "$(shutdown_time "$tmp/reran/xcrun")" -ge $((rerun_at + 3))
expect "a released run's sim shuts down once idle" true \
  test "$(shutdown_time "$tmp/released/xcrun")" -ge $((released_marker + 1))
expect "an empty marker mid-write still shuts down" true test -n "$(shutdown_time "$tmp/empty/xcrun")"
expect "an empty marker reads as a run just now" true \
  test "$(shutdown_time "$tmp/empty/xcrun")" -ge $((empty_started + 3))

echo "ios-sim-lock-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
