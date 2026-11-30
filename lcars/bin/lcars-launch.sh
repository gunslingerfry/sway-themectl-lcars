#!/usr/bin/env bash
# Toggles the LCARS launcher in the running shell.
# A rofi menu of your own that is up in this sway session is closed first, so nothing stacks over
# the apps list. The set's own pages are not rofi's, and close one another.
set -euo pipefail

here=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
for pid in $("$here/session-process" find -x rofi); do
    kill "$pid" 2>/dev/null || true
done
exec qs ipc -c lcars call launcher toggle
