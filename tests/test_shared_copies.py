"""Shared file tests: the login screen's copies of the lock screen's Common files stay in step.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

The login screen runs as the sddm user, who cannot read anyone's home directory, so
lcars/sddm/lcars/Common holds copies of the lock screen's Common files, not links to them. Nothing
but this test notices when one is changed and the other is not.
"""

import shutil
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / "lcars" / "quickshell" / "lcars-lock" / "Common"
LOGIN = ROOT / "lcars" / "sddm" / "lcars" / "Common"
# The login screen's Format.js is a cut-down file of its own: it has only what that screen uses.
OWN = {"Format.js"}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LoginScreenCopies(unittest.TestCase):
    def test_every_shared_file_is_the_lock_screens_byte_for_byte(self):
        shared = sorted(path.name for path in LOGIN.iterdir() if path.is_file() and path.name not in OWN)
        self.assertGreater(len(shared), 3)
        for name in shared:
            with self.subTest(file=name):
                self.assertTrue((LOCK / name).is_file(), f"{name} is in the login screen's Common but not the lock screen's")
                self.assertEqual((LOGIN / name).read_bytes(), (LOCK / name).read_bytes(),
                                 f"{name} differs: copy lcars-lock/Common/{name} over sddm/lcars/Common/{name}, or the other way")

    def test_the_login_screen_has_every_file_the_lock_screen_shares(self):
        missing = sorted(path.name for path in LOCK.iterdir() if path.is_file() and not (LOGIN / path.name).exists())
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
