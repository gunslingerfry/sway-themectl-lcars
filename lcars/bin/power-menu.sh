#!/bin/sh
# Opens or closes the frame's power menu on the focused output.
exec qs ipc -c lcars call power toggle
