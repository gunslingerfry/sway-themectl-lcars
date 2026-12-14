"""Clipboard history filter tests: lcars/bin/lcars-clip-store against a stand-in for cliphist.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Nothing reaches a real clipboard history.
"""

import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-clip-store"

# Writes its arguments, one to a line, to $FAKE/args, the state it was given to $FAKE/state, and
# what it read to $FAKE/stored.
CLIPHIST = r"""#!/bin/sh
for arg in "$@"; do printf '%s\n' "$arg"; done > "$FAKE/args"
printf '%s' "${CLIPBOARD_STATE-unset}" > "$FAKE/state"
cat > "$FAKE/stored"
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LcarsClipStore(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-clip-store-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.fake = self.tmp / "fake"
        for directory in (self.bin, self.fake):
            directory.mkdir()
        program = self.bin / "cliphist"
        program.write_text(CLIPHIST)
        program.chmod(0o755)
        # A shell and the tool the stand-in and the script use, beside it: PATH holds nothing else.
        for tool in ("sh", "cat"):
            (self.bin / tool).symlink_to(shutil.which(tool))

    def store(self, state, text=b"copied text", args=()):
        env = {"PATH": str(self.bin), "FAKE": str(self.fake)}
        if state is not None:
            env["CLIPBOARD_STATE"] = state
        return subprocess.run(["sh", str(SCRIPT), *args], input=text, capture_output=True, env=env, timeout=30)

    def test_a_copy_is_stored_as_before(self):
        run = self.store("data")
        self.assertEqual((run.returncode, run.stderr), (0, b""))
        self.assertEqual((self.fake / "stored").read_bytes(), b"copied text")
        self.assertEqual((self.fake / "args").read_text(), "store\n")
        self.assertEqual((self.fake / "state").read_text(), "data")

    def test_a_sensitive_copy_is_read_and_never_stored(self):
        run = self.store("sensitive", b"hunter2-made-up")
        self.assertEqual((run.returncode, run.stdout, run.stderr), (0, b"", b""))
        self.assertFalse((self.fake / "args").exists())
        self.assertFalse((self.fake / "stored").exists())

    def test_the_other_states_reach_cliphist_unchanged(self):
        for state in ("nil", "clear", "something-new", None):
            with self.subTest(state=state):
                (self.fake / "state").unlink(missing_ok=True)
                self.assertEqual(self.store(state, b"").returncode, 0)
                self.assertEqual((self.fake / "state").read_text(), "unset" if state is None else state)

    def test_arguments_go_to_cliphist_before_store(self):
        self.store("data", args=("-max-items", "50"))
        self.assertEqual((self.fake / "args").read_text().splitlines(), ["-max-items", "50", "store"])

    def test_a_large_sensitive_copy_is_drained(self):
        run = self.store("sensitive", b"x" * (4 << 20))
        self.assertEqual(run.returncode, 0)
        self.assertFalse((self.fake / "stored").exists())


if __name__ == "__main__":
    unittest.main()
