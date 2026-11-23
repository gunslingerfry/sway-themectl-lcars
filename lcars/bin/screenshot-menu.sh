#!/bin/sh
# Opens or closes the frame's screenshot menu on the focused output.
exec qs ipc -c lcars call screenshot toggle
