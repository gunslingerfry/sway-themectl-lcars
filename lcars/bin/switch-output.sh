#!/usr/bin/env bash
# Makes the next audio output the default and moves every playing stream to it. The outputs are
# WirePlumber's audio sinks in its own order, and the first follows the last. Needs wpctl; without
# it, or with fewer than two outputs, it does nothing. Streams that follow the default move with
# it; pactl, when present, also moves those that were sent to one output on purpose.
set -euo pipefail

command -v wpctl > /dev/null 2>&1 || exit 0

# The audio sink ids, one per line.
sink_ids() {
    local listed
    if listed=$(wpctl list audio sinks 2> /dev/null); then
        cut -f1 <<< "$listed"
        return
    fi
    # Older wpctl has no `list`: take the ids under Audio > Sinks in `wpctl status`.
    wpctl status | awk '
        /^Audio$/ { audio = 1; next }
        /^[^[:space:]]/ { audio = 0; sinks = 0 }
        audio && /Sinks:/ { sinks = 1; next }
        sinks && /[[:alpha:]]:[[:space:]]*$/ { sinks = 0 }
        sinks && match($0, /[0-9]+\./) { print substr($0, RSTART, RLENGTH - 1) }'
}

# The id of the default sink, or nothing.
default_id() {
    wpctl inspect @DEFAULT_AUDIO_SINK@ 2> /dev/null | awk 'NR == 1 { sub(/,$/, "", $2); print $2 }'
}

mapfile -t ids < <(sink_ids | grep -E '^[0-9]+$')
(( ${#ids[@]} >= 2 )) || exit 0

current=$(default_id || true)
next=${ids[0]}
for i in "${!ids[@]}"; do
    if [[ ${ids[i]} == "$current" ]]; then
        next=${ids[(i + 1) % ${#ids[@]}]}
        break
    fi
done

wpctl set-default "$next"

command -v pactl > /dev/null 2>&1 || exit 0
sink=$(wpctl inspect "$next" 2> /dev/null | awk -F'"' '$1 ~ /node\.name = $/ { print $2; exit }' || true)
[[ -n $sink ]] || exit 0
pactl list short sink-inputs | while IFS=$'\t' read -r stream _; do
    pactl move-sink-input "$stream" "$sink" || true
done
