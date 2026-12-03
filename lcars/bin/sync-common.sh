#!/usr/bin/env bash
# Links the canonical files in quickshell/lcars-common into each Quickshell config.
#
#   sync-common.sh [--check] [config...]
#
# Quickshell follows symlinks that leave the config directory, so the shared files stay single-source.
# Only the listed configs are linked; by default, the frame, notification, lock, and recording mark
# configs. Each gets Theme.qml. Host.qml goes only to the frame and the lock, which show the host
# name, and Format.js into Modules/ of the frame and Common/ of the lock, whenever their configs
# are linked. --check changes nothing and exits non-zero on drift.
# QS_ROOT overrides the quickshell directory (tests).
set -euo pipefail

root=${QS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../quickshell" && pwd)}
common=lcars-common
shared=(Theme.qml)
host_configs=(lcars lcars-lock)                    # the configs that use Host.qml
format_dirs=(lcars/Modules lcars-lock/Common)      # the Format.js links, by config: lcars, lcars-lock
default_configs=(lcars lcars-notify lcars-lock lcars-mark)

check=0
configs=()
for arg in "$@"; do
    case $arg in
        --check) check=1 ;;
        *) configs+=("$arg") ;;
    esac
done
((${#configs[@]})) || configs=("${default_configs[@]}")

status=0

# link_one <dir relative to root> <file>: makes dir/file a relative symlink to the canonical file.
link_one() {
    local dir=$1 file=$2
    local target="$(realpath --relative-to="$root/$dir" "$root/$common")/$file"
    local path="$root/$dir/$file"
    if [[ -L $path && $(readlink "$path") == "$target" ]]; then
        return
    fi
    if ((check)); then
        echo "drift: $dir/$file" >&2
        status=1
        return
    fi
    ln -sfn "$target" "$path"
    echo "linked $dir/$file -> $target"
}

for config in "${configs[@]}"; do
    [[ -d $root/$config ]] || continue
    for file in "${shared[@]}"; do
        link_one "$config" "$file"
    done
    [[ " ${host_configs[*]} " == *" $config "* ]] && link_one "$config" Host.qml
done

for dir in "${format_dirs[@]}"; do
    [[ " ${configs[*]} " == *" ${dir%%/*} "* && -d $root/$dir ]] && link_one "$dir" Format.js
done

exit $status
