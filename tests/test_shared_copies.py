"""Shared file tests: the login screen's copies of the lock screen's Common files stay in step.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

The login screen runs as the sddm user, who cannot read anyone's home directory, so
lcars/sddm/lcars/Common holds copies of the lock screen's Common files, not links to them, and a
theme that draws both its own way (hairline) does the same with its own. Nothing but this test
notices when one is changed and the other is not.
"""

import shutil
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
# (lock screen's Common, login screen's Common) of each theme that has either.
PAIRS = [(theme / "quickshell" / "lcars-lock" / "Common", theme / "sddm" / "lcars" / "Common")
         for theme in sorted(path.parent for path in ROOT.glob("*/theme.toml"))
         if (theme / "quickshell" / "lcars-lock" / "Common").is_dir() or (theme / "sddm" / "lcars" / "Common").is_dir()]
# The login screen's Format.js is a cut-down file of its own: it has only what that screen uses.
OWN = {"Format.js"}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LoginScreenCopies(unittest.TestCase):
    def test_every_shared_file_is_the_lock_screens_byte_for_byte(self):
        self.assertGreaterEqual(len(PAIRS), 2)
        for lock, login in PAIRS:
            shared = sorted(path.name for path in login.iterdir() if path.is_file() and path.name not in OWN)
            self.assertGreater(len(shared), 3)
            for name in shared:
                with self.subTest(theme=login.parents[2].name, file=name):
                    self.assertTrue((lock / name).is_file(), f"{name} is in the login screen's Common but not the lock screen's")
                    self.assertEqual((login / name).read_bytes(), (lock / name).read_bytes(),
                                     f"{name} differs: copy lcars-lock/Common/{name} over sddm/lcars/Common/{name}, or the other way")

    def test_the_login_screen_has_every_file_the_lock_screen_shares(self):
        for lock, login in PAIRS:
            with self.subTest(theme=lock.parents[2].name):
                self.assertEqual(sorted(path.name for path in lock.iterdir() if path.is_file() and not (login / path.name).exists()), [])


if __name__ == "__main__":
    unittest.main()
