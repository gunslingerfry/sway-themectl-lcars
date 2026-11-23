#!/usr/bin/env bash
# Restart the LCARS frame: stop it, wait until it is really gone, then start it again.
# Starting too soon is refused by Quickshell's no-duplicate check and leaves the frame down.
set -uo pipefail

qs kill -c lcars >/dev/null 2>&1
for _ in $(seq 1 50); do
    qs ipc -c lcars show >/dev/null 2>&1 || break
    sleep 0.1
done
exec qs -c lcars -n -d
