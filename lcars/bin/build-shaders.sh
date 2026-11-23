#!/usr/bin/env bash
# Compile every <config>/shaders/*.frag to a .qsb next to it.
# Usage: build-shaders.sh [CONFIG_DIR]   (default: the theme's quickshell/lcars)
# The set ships the compiled .qsb files, so without qsb this keeps them and says so; it fails then
# only if one is missing. Idempotent; exits non-zero if no shader is found or any compile fails.
# QSB names the qsb program; by default it is qsb on PATH, else /usr/lib/qt6/bin/qsb.
set -euo pipefail

QSB=${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}
readonly QSB
readonly DEFAULT_CONFIG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/quickshell/lcars"

compile_one() {
    local src=$1 out=${1}.qsb
    "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$src"
}

main() {
    local config=${1:-$DEFAULT_CONFIG}
    local -a sources=()
    shopt -s nullglob
    sources=("$config"/shaders/*.frag)
    (( ${#sources[@]} > 0 )) || { echo "build-shaders: no shaders in $config/shaders" >&2; return 1; }
    local src
    if [[ ! -x $QSB ]]; then
        for src in "${sources[@]}"; do
            [[ -f $src.qsb ]] || { echo "build-shaders: qsb not found at $QSB, and ${src##*/}.qsb is missing" >&2; return 1; }
        done
        echo "build-shaders: qsb not found at $QSB; keeping the compiled shaders the set ships"
        return 0
    fi
    for src in "${sources[@]}"; do
        compile_one "$src"
        echo "build-shaders: ${src##*/} -> ${src##*/}.qsb"
    done
}

main "$@"
