#!/bin/sh
# Opens or closes the frame's themes page on the focused output.
exec qs ipc -c lcars call themes toggle
