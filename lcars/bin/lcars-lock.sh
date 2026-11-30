#!/usr/bin/env bash
# Locks the session with the LCARS lock screen and returns once the session is secure.
#
# Starts `qs -c lcars-lock` (ext-session-lock client) and polls its IPC property until the compositor
# confirms every output is covered, so swayidle's before-sleep can suspend right after this returns.
# Exits 0 when the session is locked, whether by Quickshell or by the fallback, and 1 when
# it could not make sure of a lock, which it also says in a notification.
#
# Both lockers sign you in through the PAM service that swaylock's package installs,
# /etc/pam.d/swaylock. Without that file neither would take your password, so neither is
# started: a lock nobody can open is worse than none. LCARS_PAM_SERVICE names another file to
# look for (tests).
#
# Fallback: if the Quickshell lock is not secure within 3 s (config missing, another locker active,
# crash on start), it is killed and `swaylock -f -C ~/.config/swaylock/config` takes over; swaylock
# also takes over an orphaned session lock. If swaylock is already running, nothing is started.
# With no swaylock either, a Quickshell lock that started is left running, since stopping it
# could leave the session locked with nothing to unlock it; this says the session may not be
# locked, or is not when nothing started, and exits 1.
# Only lockers of this sway session count (bin/session-process find): another user's, or one in
# another session of yours, never stands in for this session's lock.
set -euo pipefail

HERE=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
readonly HERE
readonly CONFIG=lcars-lock
readonly SWAYLOCK_CONFIG=$HOME/.config/swaylock/config
readonly PAM_SERVICE=${LCARS_PAM_SERVICE:-/etc/pam.d/swaylock}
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

# Reports that the lock failed, on stderr and in a notification, and exits 1.
# $1 is what that means for the session, $2 the reason.
give_up() {
    echo "lcars-lock: $1: $2" >&2
    if command -v notify-send > /dev/null; then
        notify-send -u critical "$1" "$2" || true
    fi
    exit 1
}

# Hands the lock to swaylock. $1 says why the Quickshell lock is not the one locking.
# The Quickshell locker is stopped only when swaylock is there to take over what it leaves.
fall_back() {
    if ! command -v swaylock > /dev/null; then
        is_running && give_up "The session may not be locked" "$1, and swaylock is not installed to take over"
        give_up "The session is not locked" "$1, and swaylock is not installed"
    fi
    local pid
    for pid in $(lock_pids); do
        qs kill --pid "$pid" >/dev/null 2>&1 || true
    done
    echo "lcars-lock: $1, falling back to swaylock" >&2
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
    [[ -r $PAM_SERVICE ]] || give_up "The session is not locked" "$PAM_SERVICE is missing, so no lock could sign you back in"
    qs -c "$CONFIG" -n -d || fall_back "the Quickshell lock did not start"
    wait_secure && exit 0
    fall_back "the Quickshell lock is not secure"
}

main "$@"
