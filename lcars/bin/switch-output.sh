#!/usr/bin/env bash
# Makes the next audio output the default and moves every playing stream to it, except the streams a
# combined output or a filter feeds its own devices with. The first output follows the last. pactl
# lists every output, combined ones included; without it, wpctl steps through the devices alone, and
# only the streams that follow the default move. With neither, or with fewer than two outputs, it
# does nothing.
set -euo pipefail
export LC_ALL=C     # pactl's labels are read below, and it translates them

# The entry after $1 in the list that follows it, or the first when $1 is not there.
next_after() {
    local current=$1 i
    shift
    local all=("$@")
    for i in "${!all[@]}"; do
        if [[ ${all[i]} == "$current" ]]; then
            printf '%s\n' "${all[(i + 1) % ${#all[@]}]}"
            return
        fi
    done
    printf '%s\n' "${all[0]}"
}

# The ids of the streams that no filter or combined output owns, one per line.
free_streams() {
    pactl list sink-inputs | awk '
        function flush() { if (id != "" && !owned) print id }
        /^Sink Input #/ { flush(); id = substr($3, 2); owned = 0 }
        $1 == "node.link-group" { owned = 1 }
        END { flush() }'
}

# The audio sink ids WirePlumber lists, one per line.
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

if command -v pactl > /dev/null 2>&1 && listed=$(pactl list short sinks 2> /dev/null); then
    mapfile -t names < <(cut -f2 <<< "$listed")
    (( ${#names[@]} >= 2 )) || exit 0
    current=$(pactl info | sed -n 's/^Default Sink: //p')
    next=$(next_after "$current" "${names[@]}")
    pactl set-default-sink "$next"
    free_streams | while read -r stream; do
        pactl move-sink-input "$stream" "$next" || true
    done
    exit 0
fi

command -v wpctl > /dev/null 2>&1 || exit 0
mapfile -t ids < <(sink_ids | grep -E '^[0-9]+$')
(( ${#ids[@]} >= 2 )) || exit 0
wpctl set-default "$(next_after "$(default_id || true)" "${ids[@]}")"
