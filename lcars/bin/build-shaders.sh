#!/usr/bin/env bash
# Compile each <config>/shaders/*.frag whose compiled .qsb beside it is missing or out of date.
# Usage: build-shaders.sh [CONFIG_DIR]   (default: the theme's quickshell/lcars)
#
# The set ships the compiled .qsb files, and git tracks them. Compiling them all at every build
# would leave a clone with changed files wherever its qsb writes other bytes than the one they
# were made with, so a shader is compiled only when it has to be:
#   - its .qsb is missing,
#   - its source has changed since its .qsb was made, or
#   - this qsb cannot read its .qsb, which is what a .qsb from a newer Qt looks like.
# shaders/compiled.sha256 records each source's checksum at its last compile, and is how a changed
# source is told. Change a shader, run this, and commit the .qsb and that file with the source.
# LCARS_REBUILD_SHADERS=1 compiles them all.
#
# Without qsb this keeps what is there and says so; it fails then only if a .qsb is missing.
# Idempotent; exits non-zero if no shader is found or a compile fails.
# QSB names the qsb program; by default it is qsb on PATH, else /usr/lib/qt6/bin/qsb.
set -euo pipefail
export LC_ALL=C     # one order for the shaders, and so for the record, whatever the locale

QSB=${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}
readonly QSB
readonly DEFAULT_CONFIG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/quickshell/lcars"
readonly SUMS=compiled.sha256

compile_one() {
    local src=$1 out=${1}.qsb
    "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$src"
}

# Prints the line of $SUMS for the source $1: its checksum and its name without the directory.
sum_line() {
    (cd "${1%/*}" && sha256sum -- "${1##*/}")
}

# Whether the compiled copy of the source $1 is there, was made from the source as it is now,
# and can be read by this qsb, which prints nothing for a file it cannot read.
is_current() {
    local src=$1 sums=${1%/*}/$SUMS
    [[ -f $src.qsb && -f $sums ]] || return 1
    grep -qxF -- "$(sum_line "$src")" "$sums" || return 1
    [[ -n $("$QSB" -d "$src.qsb" 2> /dev/null) ]]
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
    local compiled=0
    for src in "${sources[@]}"; do
        if [[ -z ${LCARS_REBUILD_SHADERS:-} ]] && is_current "$src"; then
            continue
        fi
        compile_one "$src"
        echo "build-shaders: ${src##*/} -> ${src##*/}.qsb"
        compiled=1
    done
    # Every source has a current .qsb now. The record is rewritten only when it would change,
    # so a build that compiled nothing, or only for this Qt, leaves the file as git has it.
    local sums=$config/shaders/$SUMS fresh
    fresh=$(for src in "${sources[@]}"; do sum_line "$src"; done)
    if [[ ! -f $sums || $fresh != "$(< "$sums")" ]]; then
        printf '%s\n' "$fresh" > "$sums"
    fi
    (( compiled )) || echo "build-shaders: the compiled shaders are current"
}

main "$@"
