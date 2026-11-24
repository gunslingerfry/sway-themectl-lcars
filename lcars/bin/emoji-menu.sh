#!/bin/sh
# Opens or closes the frame's emoji page on the focused output.
exec qs ipc -c lcars call emoji toggle
