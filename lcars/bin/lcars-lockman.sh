#!/usr/bin/env bash
# Manual lock (keybinding, power menu): locks the screen, switches outputs off after 300 s of
# inactivity while locked, and stops that timer once the session is unlocked.
set -euo pipefail

HERE=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
readonly HERE
readonly DPMS_TIMEOUT=300

# Whether a locker of this sway session still runs (see bin/session-process find).
locker_alive() {
    [[ -n $("$HERE/session-process" find -f '^qs -c lcars-lock( |$)') || -n $("$HERE/session-process" find -x swaylock) ]]
}

# The output-off timer needs swayidle; without it the lock still works, and the outputs stay on.
TIMER=""
if command -v swayidle > /dev/null 2>&1; then
    swayidle -w \
        timeout "$DPMS_TIMEOUT" 'swaymsg "output * power off"' \
        resume 'swaymsg "output * power on"' &
    TIMER=$!
fi
trap '[[ -z $TIMER ]] || kill "$TIMER" 2>/dev/null || true' EXIT

"$HERE/lcars-lock.sh"
while locker_alive; do
    sleep 0.5
done
