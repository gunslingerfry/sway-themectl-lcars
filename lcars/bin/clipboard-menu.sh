#!/bin/sh
# Opens or closes the frame's clipboard page on the focused output.
exec qs ipc -c lcars call clipboard toggle
