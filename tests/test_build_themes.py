"""Builds every theme of the set with sway-themectl, in a temporary home directory.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
A build needs no sway session. It works on a copy of the set, so the real one gains no generated
files. The test is skipped when sway-themectl is not on PATH, or when a program that makes the files
it checks is missing: rsvg-convert, qsb, or bash. The theme itself needs none of them.
"""

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SET = Path(__file__).resolve().parents[1]
THEMES = sorted(path.parent.name for path in SET.glob("*/theme.toml"))
TOOL = shutil.which("sway-themectl")
QSB = shutil.which("qsb") or os.environ.get("QSB") or "/usr/lib/qt6/bin/qsb"
MISSING = [name for name in ("rsvg-convert", "bash") if not shutil.which(name)]
if not (shutil.which("qsb") or os.access(QSB, os.X_OK)):
    MISSING.append("qsb")


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipUnless(TOOL, "sway-themectl is not on PATH; put its bin directory on PATH to run this test")
@unittest.skipIf(MISSING, "the build hooks need " + ", ".join(MISSING))
class BuildEveryTheme(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.home = Path(tempfile.mkdtemp(prefix="build-themes-"))
        cls.addClassCleanup(shutil.rmtree, cls.home, True)
        cls.copy = cls.home / ".config" / "themes" / SET.name
        shutil.copytree(SET, cls.copy, symlinks=True, ignore=shutil.ignore_patterns(
            "generated", "*.qsb", "__pycache__", "tests", "tools"))
        for login in cls.copy.glob("*/sddm/lcars"):     # an earlier build's files would hide a missing one
            for name in ("Palette.qml", "ship.png", "wallpaper-left.png"):
                (login / name).unlink(missing_ok=True)
            shutil.rmtree(login / "fonts", ignore_errors=True)
        cls.env = {"HOME": str(cls.home), "PATH": os.environ["PATH"], "PYTHONDONTWRITEBYTECODE": "1"}

    def build(self, theme):
        return subprocess.run([TOOL, "build", f"{SET.name}/{theme}"], env=self.env,
                              capture_output=True, text=True, check=False, cwd=self.home)

    def test_the_set_has_themes(self):
        self.assertIn("lcars", THEMES)
        self.assertEqual(len(THEMES), 11)

    def test_every_theme_builds_with_its_files(self):
        for theme in THEMES:
            with self.subTest(theme=theme):
                done = self.build(theme)
                self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
                generated = self.copy / theme / "generated"
                for name in ("theme.json", "ship.png", "wallpaper-left.png", "wallpaper-right.png"):
                    self.assertTrue((generated / name).is_file(), f"{theme}: {name} was not built")
                tokens = json.loads((generated / "theme.json").read_text(encoding="utf-8"))
                self.assertEqual(tokens["name"], theme)
                login = self.copy / theme / "sddm" / "lcars"
                for name in ("Palette.qml", "ship.png", "wallpaper-left.png"):
                    self.assertTrue((login / name).is_file(), f"{theme}: the login screen has no {name}")
                carried = {path.name for path in (self.copy / theme / "fonts").glob("*")}
                self.assertEqual({path.name for path in (login / "fonts").glob("*")}, carried)

    def test_no_template_notice_is_left_unexpanded(self):
        done = self.build("lcars")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        for path in (self.copy / "lcars" / "generated").iterdir():
            if path.suffix in {".conf", ".ini", ".css", ".rasi", ".lua", ".zsh", ".svg", ".qml", ".colorscheme"}:
                text = path.read_text(encoding="utf-8")
                self.assertNotIn("$source_", text, path.name)
                self.assertNotIn("$theme_name", text, path.name)


if __name__ == "__main__":
    unittest.main()
