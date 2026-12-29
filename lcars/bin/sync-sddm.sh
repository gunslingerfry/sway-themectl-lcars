#!/usr/bin/env bash
# Copy the generated files the SDDM theme needs into sddm/lcars/, which must be self-contained
# because the sddm user cannot read $HOME. Run after the templates and wallpapers are built.
# The wallpaper and the ship are left out when the build made none (they need rsvg-convert and
# python3); the login screen is then black behind its frame, or has no ship. A theme that carries
# fonts in fonts/ gets them copied too, with their licence.
# Usage: sync-sddm.sh [THEME_DIR]   (default: THEME_DIR from the environment, else this script's parent)
set -euo pipefail

readonly FILES=(sddm-Palette.qml:Palette.qml wallpaper-left.png:wallpaper-left.png ship.png:ship.png)
readonly OPTIONAL=" wallpaper-left.png ship.png "

main() {
    local theme=${1:-${THEME_DIR:-$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/..}}
    local dest=$theme/sddm/lcars entry src
    [[ -d $dest ]] || { echo "sync-sddm: $dest not found" >&2; exit 1; }
    for entry in "${FILES[@]}"; do
        src=$theme/generated/${entry%%:*}
        if [[ ! -f $src && $OPTIONAL == *" ${entry%%:*} "* ]]; then
            echo "sync-sddm: no $src; the login screen goes without it"
            rm -f "$dest/${entry##*:}"      # not last build's, which may be another theme's
            continue
        fi
        [[ -f $src ]] || { echo "sync-sddm: missing $src" >&2; exit 1; }
        # 0644: the renderer's temp files are 0600, which the sddm user could not read after a root copy.
        install -m 0644 "$src" "$dest/${entry##*:}"
        echo "synced ${entry##*:}"
    done
    rm -rf "$dest/fonts"                    # a font the theme no longer carries goes too
    if [[ -d $theme/fonts ]]; then
        install -d -m 0755 "$dest/fonts"
        install -m 0644 "$theme"/fonts/* "$dest/fonts/"
        echo "synced fonts/"
    fi
}

main "$@"
