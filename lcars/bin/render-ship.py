#!/usr/bin/env python3
"""Render the ship a theme hangs in its wallpaper, as ship.png in its generated/ directory.

Usage: render-ship.py GENERATED_DIR

Reads GENERATED_DIR/theme.json. `wallpaper.ship` names a drawing: ships/draw-<name>.py beside this
script, which prints an SVG and takes --line, --accent, and --pale colours. Those come from the
roles frame_primary, focus, and text_body unless `wallpaper.ship_line`, `ship_accent`, or
`ship_pale` names another role or gives a #rrggbb value. The image has the drawing's own size
unless `wallpaper.ship_pixels` gives its height in pixels, for a drawing shown larger than it is
drawn. A theme that names no ship gets none, and a ship.png left by an earlier build is removed.
Exits non-zero, leaving any existing ship.png alone, if theme.json is unreadable, the drawing is
unknown, a colour or `ship_pixels` does not resolve, or the drawing or rsvg-convert fails.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

DEFAULT_ROLES = {"line": "frame_primary", "accent": "focus", "pale": "text_body"}
PIXELS = range(64, 4321)        # the heights `ship_pixels` may ask for
OUTPUT = "ship.png"


def fail(message):
    sys.exit("render-ship: " + message)


def colour_for(tokens, part):
    """The colour of one part of the drawing: the theme's own choice, else the part's usual role."""
    choice = tokens.get("wallpaper", {}).get("ship_" + part, DEFAULT_ROLES[part])
    value = choice if str(choice).startswith("#") else tokens.get("role", {}).get(choice)
    if not isinstance(value, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        fail(f"ship_{part}: '{choice}' is neither a #rrggbb colour nor a role that holds one")
    return value.lower()


def run(command, what, **options):
    """Run one step of the render and return its stdout; any failure ends the script."""
    try:
        done = subprocess.run(command, capture_output=True, check=False, **options)
    except OSError as err:
        fail(f"{what}: {err}")
    if done.returncode != 0:
        fail(f"{what} failed: {done.stderr.decode(errors='replace').strip()}")
    return done.stdout


def main():
    if len(sys.argv) != 2:
        fail("usage: render-ship.py GENERATED_DIR")
    generated = Path(sys.argv[1])
    output = generated / OUTPUT
    try:
        tokens = json.loads((generated / "theme.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as err:
        fail(f"cannot read theme.json: {err}")
    name = tokens.get("wallpaper", {}).get("ship", "")
    if not name:
        output.unlink(missing_ok=True)
        return
    drawing = Path(__file__).resolve().parent / "ships" / f"draw-{name}.py"
    if not re.fullmatch(r"[a-z0-9-]+", str(name)) or not drawing.is_file():
        fail(f"no drawing for ship '{name}' (expected {drawing})")
    command = [sys.executable, "-I", str(drawing)]
    for part in DEFAULT_ROLES:
        command += ["--" + part, colour_for(tokens, part)]
    pixels = tokens.get("wallpaper", {}).get("ship_pixels")
    if pixels is not None and (isinstance(pixels, bool) or not isinstance(pixels, int) or pixels not in PIXELS):
        fail(f"ship_pixels: {pixels!r} is not a whole number from {PIXELS.start} to {PIXELS.stop - 1}")
    size = [] if pixels is None else ["--height", str(pixels), "--keep-aspect-ratio"]
    svg = run(command, f"drawing '{name}'")
    handle, scratch = tempfile.mkstemp(prefix=OUTPUT + ".", dir=generated)
    os.close(handle)
    try:
        run(["rsvg-convert", "--format", "png", *size, "--output", scratch], "rsvg-convert", input=svg)
        os.chmod(scratch, 0o644)
        os.replace(scratch, output)
    finally:
        if os.path.exists(scratch):
            os.unlink(scratch)
    print(f"rendered {output}")


if __name__ == "__main__":
    main()
