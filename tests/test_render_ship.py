"""Wallpaper ship tests: the real render-ship.py and ship drawings against a throwaway generated/ directory.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The cases that produce an image need rsvg-convert, as the build does, and are skipped without it.
"""

import json
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
BIN = Path(__file__).resolve().parents[1] / "lcars" / "bin"
RENDER = BIN / "render-ship.py"
DRAWINGS = sorted((BIN / "ships").glob("draw-*.py"))
ROLES = {"frame_primary": "#EB943A", "frame_secondary": "#66ff99", "focus": "#ea9c72", "text_body": "#f5f6fa"}
COLOURS = ["--line", "#eb943a", "--accent", "#ea9c72", "--pale", "#f5f6fa"]
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
NEEDS_RSVG = unittest.skipUnless(shutil.which("rsvg-convert"), "rsvg-convert is not installed")


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class RenderShip(unittest.TestCase):
    def setUp(self):
        self.generated = Path(tempfile.mkdtemp(prefix="render-ship-"))
        self.addCleanup(shutil.rmtree, self.generated, True)
        self.ship = self.generated / "ship.png"

    def render(self, wallpaper=None, write_tokens=True):
        """Run render-ship.py on a theme.json holding ROLES and, when given, this `wallpaper` group."""
        if write_tokens:
            tokens = {"name": "fixture", "role": ROLES}
            if wallpaper is not None:
                tokens["wallpaper"] = wallpaper
            (self.generated / "theme.json").write_text(json.dumps(tokens), encoding="utf-8")
        return subprocess.run([sys.executable, "-I", str(RENDER), str(self.generated)],
                              capture_output=True, text=True, check=False)

    @NEEDS_RSVG
    def test_named_ship_is_rendered_as_png_with_no_scratch_file_left(self):
        done = self.render({"ship": "shuttlecraft"})
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.ship.read_bytes()[:8], PNG_MAGIC)
        self.assertEqual(sorted(entry.name for entry in self.generated.iterdir()), ["ship.png", "theme.json"])

    @NEEDS_RSVG
    def test_colour_can_be_another_role_or_a_literal(self):
        self.render({"ship": "shuttlecraft"})
        usual = self.ship.read_bytes()
        self.render({"ship": "shuttlecraft", "ship_accent": "frame_secondary"})
        by_role = self.ship.read_bytes()
        self.render({"ship": "shuttlecraft", "ship_accent": "#66FF99"})
        by_value = self.ship.read_bytes()
        self.assertNotEqual(usual, by_role)
        self.assertEqual(by_role, by_value)

    @NEEDS_RSVG
    def test_ship_pixels_sets_the_height_of_the_image(self):
        self.render({"ship": "shuttlecraft"})
        own = struct.unpack(">II", self.ship.read_bytes()[16:24])
        self.render({"ship": "shuttlecraft", "ship_pixels": 300})
        width, height = struct.unpack(">II", self.ship.read_bytes()[16:24])
        self.assertEqual(height, 300)
        self.assertAlmostEqual(width / height, own[0] / own[1], places=1)

    def test_theme_without_a_ship_loses_a_stale_image(self):
        for wallpaper in (None, {}, {"ship": ""}):
            with self.subTest(wallpaper=wallpaper):
                self.ship.write_bytes(b"stale")
                done = self.render(wallpaper)
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertFalse(self.ship.exists())

    def test_failures_exit_non_zero_and_keep_the_existing_image(self):
        cases = {
            "unknown drawing": ({"ship": "no-such-ship"}, "no drawing for ship 'no-such-ship'"),
            "name outside ships/": ({"ship": "../render-ship"}, "no drawing for ship"),
            "unknown role": ({"ship": "shuttlecraft", "ship_line": "no_such_role"}, "ship_line"),
            "malformed colour": ({"ship": "shuttlecraft", "ship_pale": "#12"}, "ship_pale"),
            "height that is no number": ({"ship": "shuttlecraft", "ship_pixels": "tall"}, "ship_pixels"),
            "height out of range": ({"ship": "shuttlecraft", "ship_pixels": 20000}, "ship_pixels"),
        }
        for label, (wallpaper, message) in cases.items():
            with self.subTest(label):
                self.ship.write_bytes(b"old")
                done = self.render(wallpaper)
                self.assertNotEqual(done.returncode, 0)
                self.assertIn(message, done.stderr)
                self.assertEqual(self.ship.read_bytes(), b"old")

    def test_missing_theme_json_fails(self):
        done = self.render(write_tokens=False)
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("cannot read theme.json", done.stderr)


class ShipDrawings(unittest.TestCase):
    """What render-ship.py relies on from every ships/draw-*.py."""

    def draw(self, drawing, *arguments):
        return subprocess.run([sys.executable, "-I", str(drawing), *arguments], capture_output=True, text=True, check=False)

    def test_every_drawing_takes_the_three_colours_and_prints_a_textless_svg(self):
        self.assertTrue(DRAWINGS)
        for drawing in DRAWINGS:
            with self.subTest(drawing.name):
                done = self.draw(drawing, *COLOURS)
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertIn("<svg", done.stdout[:300])
                self.assertTrue(done.stdout.rstrip().endswith("</svg>"))
                self.assertNotIn("<text", done.stdout)
                self.assertEqual(done.stdout, self.draw(drawing, *COLOURS).stdout, "differs between runs")

    def test_every_drawing_rejects_a_malformed_colour(self):
        for drawing in DRAWINGS:
            with self.subTest(drawing.name):
                self.assertNotEqual(self.draw(drawing, "--accent", "green").returncode, 0)


if __name__ == "__main__":
    unittest.main()
