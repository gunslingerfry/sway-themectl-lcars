#!/usr/bin/env bash
# Render every wallpaper-*.svg in a generated/ directory to a 3440x1440 PNG next to it, then the
# theme's ship, if its tokens name one, as ship.png (see render-ship.py).
# Usage: render-wallpaper.sh [GENERATED_DIR]   (default: ../generated relative to this script)
# Idempotent. Without rsvg-convert it renders nothing and says so, and without python3 it draws
# no ship; the frame then shows its stars alone. Exits non-zero if no SVG is found or any render
# fails.
set -euo pipefail

readonly WIDTH=3440
readonly HEIGHT=1440

render_one() {
    local svg=$1 png=${1%.svg}.png tmp
    tmp=$(mktemp "${png}.XXXXXX")
    if rsvg-convert --width "$WIDTH" --height "$HEIGHT" --format png --output "$tmp" "$svg"; then
        mv -f "$tmp" "$png"
    else
        rm -f "$tmp"
        echo "render-wallpaper: failed to render $svg" >&2
        return 1
    fi
}

main() {
    if ! command -v rsvg-convert >/dev/null; then
        echo "render-wallpaper: rsvg-convert not found; no still wallpapers and no ship were rendered"
        return 0
    fi
    local here
    here=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
    local dir=${1:-$here/../generated}
    local svgs=("$dir"/wallpaper-*.svg)
    [[ -e ${svgs[0]} ]] || { echo "render-wallpaper: no wallpaper-*.svg in $dir" >&2; exit 1; }
    local svg
    for svg in "${svgs[@]}"; do
        render_one "$svg"
        echo "rendered ${svg%.svg}.png"
    done
    local python=/usr/bin/python3       # not one that a project or pyenv puts first
    [[ -x $python ]] || python=$(command -v python3) || {
        echo "render-wallpaper: python3 not found; no ship was drawn"
        return 0
    }
    "$python" -I "$here/render-ship.py" "$dir"
}

main "$@"
