#!/bin/bash
# Locks the session with the LCARS lock screen and returns once the session is secure.
#
# Starts `qs -c lcars-lock` (ext-session-lock client) and polls its IPC property until the compositor
# confirms every output is covered, so swayidle's before-sleep can suspend right after this returns.
# Exits 0 when the session is locked, whether by Quickshell or by the fallback.
#
# Fallback: if the Quickshell lock is not secure within 3 s (config missing, another locker active,
# crash on start), it is killed and `swaylock -f -C ~/.config/swaylock/config` takes over; swaylock
# also takes over an orphaned session lock. If swaylock is already running, nothing is started.
# Only lockers of this sway session count (bin/session-process find): another user's, or one in
# another session of yours, never stands in for this session's lock.
set -euo pipefail

HERE=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
readonly HERE
readonly CONFIG=lcars-lock
readonly SWAYLOCK_CONFIG=$HOME/.config/swaylock/config
readonly POLL_STEPS=30    # x 0.1 s

# Prints the ids of this session's Quickshell lock processes.
lock_pids() {
    "$HERE/session-process" find -f "^qs -c $CONFIG( |\$)"
}

is_running() {
    [[ -n $(lock_pids) ]]
}

# Whether this session's Quickshell lock reports every output covered.
is_secure() {
    local pid
    for pid in $(lock_pids); do
        [[ $(qs ipc --pid "$pid" prop get lock secure 2>/dev/null || true) == true ]] && return 0
    done
    return 1
}

wait_secure() {
    local step
    for ((step = 0; step < POLL_STEPS; step++)); do
        is_secure && return 0
        sleep 0.1
    done
    return 1
}

fall_back() {
    echo "lcars-lock: Quickshell lock not secure, falling back to swaylock" >&2
    local pid
    for pid in $(lock_pids); do
        qs kill --pid "$pid" >/dev/null 2>&1 || true
    done
    if [[ -r $SWAYLOCK_CONFIG ]]; then
        exec swaylock -f -C "$SWAYLOCK_CONFIG"
    fi
    exec swaylock -f
}

main() {
    [[ -z $("$HERE/session-process" find -x swaylock) ]] || exit 0
    if is_running && is_secure; then
        exit 0
    fi
    qs -c "$CONFIG" -n -d || fall_back
    wait_secure && exit 0
    fall_back
}

main "$@"
