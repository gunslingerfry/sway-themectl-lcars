"""Shader build tests: lcars/bin/build-shaders.sh against a stand-in qsb, and the record the set ships.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

The stand-in qsb writes a file it can later tell is its own, so the tests need no Qt. They are
skipped with a message when bash or sha256sum is missing.
"""

import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "build-shaders.sh"
SHADERS = ROOT / "lcars" / "quickshell" / "lcars" / "shaders"
RECORD = "compiled.sha256"
MISSING = [name for name in ("bash", "sha256sum") if not shutil.which(name)]

# `-d FILE` prints a line for a file this stand-in wrote and nothing for any other, as qsb prints
# nothing for a file it cannot read. Any other call compiles: it writes the file named after -o
# and adds the source's name, the last argument, to $QSB_LOG.
FAKE_QSB = """#!/bin/sh
if [ "$1" = -d ]; then
    grep -q '^compiled by the stand-in' "$2" 2> /dev/null && echo "Stage: Fragment"
    exit 0
fi
while [ $# -gt 1 ]; do
    if [ "$1" = -o ]; then out=$2; fi
    shift
done
if [ -n "${QSB_FAILS:-}" ]; then exit 1; fi
echo "compiled by the stand-in from $(basename "$1")" > "$out"
basename "$1" >> "$QSB_LOG"
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipIf(MISSING, f"not installed: {', '.join(MISSING)}")
class BuildShaders(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-shaders-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.shaders = self.tmp / "config" / "shaders"
        self.shaders.mkdir(parents=True)
        (self.shaders / "a.frag").write_text("void main() { /* a */ }\n")
        (self.shaders / "b.frag").write_text("void main() { /* b */ }\n")
        self.qsb = self.tmp / "qsb"
        self.qsb.write_text(FAKE_QSB)
        self.qsb.chmod(0o755)
        self.log = self.tmp / "compiled.log"

    def build(self, **env):
        """Run the build once. Returns (exit status, its output, the sources it compiled)."""
        self.log.unlink(missing_ok=True)
        run = subprocess.run(
            ["bash", str(SCRIPT), str(self.tmp / "config")], capture_output=True, text=True,
            env={"PATH": os.environ["PATH"], "QSB": str(self.qsb), "QSB_LOG": str(self.log), **env})
        compiled = self.log.read_text().split() if self.log.exists() else []
        return run.returncode, run.stdout + run.stderr, compiled

    def record(self):
        return (self.shaders / RECORD).read_text()

    def test_the_first_build_compiles_every_shader_and_records_each(self):
        status, _, compiled = self.build()
        self.assertEqual(status, 0)
        self.assertEqual(compiled, ["a.frag", "b.frag"])
        digest = hashlib.sha256((self.shaders / "a.frag").read_bytes()).hexdigest()
        self.assertEqual(self.record().splitlines()[0], f"{digest}  a.frag")
        self.assertEqual(len(self.record().splitlines()), 2)

    def test_a_second_build_compiles_nothing_and_leaves_the_record_alone(self):
        self.build()
        os.utime(self.shaders / RECORD, ns=(1, 1))      # any rewrite now moves the time, however coarse the clock
        before = (self.record(), (self.shaders / RECORD).stat().st_mtime_ns)
        status, output, compiled = self.build()
        self.assertEqual((status, compiled), (0, []))
        self.assertIn("current", output)
        self.assertEqual((self.record(), (self.shaders / RECORD).stat().st_mtime_ns), before)

    def test_a_changed_source_is_compiled_again_and_only_that_one(self):
        self.build()
        (self.shaders / "b.frag").write_text("void main() { /* b, changed */ }\n")
        status, _, compiled = self.build()
        self.assertEqual((status, compiled), (0, ["b.frag"]))
        digest = hashlib.sha256((self.shaders / "b.frag").read_bytes()).hexdigest()
        self.assertIn(f"{digest}  b.frag", self.record())

    def test_a_compiled_copy_qsb_cannot_read_is_compiled_again(self):
        self.build()
        before = self.record()
        (self.shaders / "a.frag.qsb").write_text("made by a newer Qt\n")
        status, _, compiled = self.build()
        self.assertEqual((status, compiled), (0, ["a.frag"]))
        self.assertEqual(self.record(), before)

    def test_a_missing_compiled_copy_is_compiled(self):
        self.build()
        (self.shaders / "b.frag.qsb").unlink()
        self.assertEqual(self.build()[2], ["b.frag"])

    def test_a_source_with_no_line_in_the_record_is_compiled(self):
        self.build()
        (self.shaders / RECORD).write_text(self.record().splitlines()[0] + "\n")
        self.assertEqual(self.build()[2], ["b.frag"])
        self.assertEqual(len(self.record().splitlines()), 2)

    def test_rebuild_all_compiles_them_all(self):
        self.build()
        self.assertEqual(self.build(LCARS_REBUILD_SHADERS="1")[2], ["a.frag", "b.frag"])

    def test_without_qsb_the_compiled_shaders_are_kept(self):
        self.build()
        before = [(self.shaders / name).read_text() for name in ("a.frag.qsb", "b.frag.qsb", RECORD)]
        (self.shaders / "a.frag").write_text("void main() { /* a, changed */ }\n")
        status, output, compiled = self.build(QSB=str(self.tmp / "no-qsb"))
        self.assertEqual((status, compiled), (0, []))
        self.assertIn("keeping the compiled shaders", output)
        self.assertEqual([(self.shaders / name).read_text() for name in ("a.frag.qsb", "b.frag.qsb", RECORD)], before)

    def test_without_qsb_a_missing_compiled_copy_is_an_error(self):
        status, output, _ = self.build(QSB=str(self.tmp / "no-qsb"))
        self.assertNotEqual(status, 0)
        self.assertIn("a.frag.qsb is missing", output)

    def test_a_failed_compile_fails_the_build_and_records_nothing(self):
        status, _, _ = self.build(QSB_FAILS="1")
        self.assertNotEqual(status, 0)
        self.assertFalse((self.shaders / RECORD).exists())

    def test_no_shaders_is_an_error(self):
        for source in self.shaders.glob("*.frag"):
            source.unlink()
        status, output, _ = self.build()
        self.assertNotEqual(status, 0)
        self.assertIn("no shaders", output)


class ShippedRecord(unittest.TestCase):
    """The record in git matches the sources in git, so a clone's first build compiles nothing.

    A shader changed without running the build fails here: its .qsb would be the old one.
    """

    def test_every_source_has_a_compiled_copy_and_its_checksum_on_record(self):
        record = (SHADERS / RECORD).read_text().splitlines()
        sources = sorted(SHADERS.glob("*.frag"))
        self.assertGreater(len(sources), 0)
        for source in sources:
            with self.subTest(shader=source.name):
                self.assertTrue(source.with_name(source.name + ".qsb").is_file())
                self.assertIn(f"{hashlib.sha256(source.read_bytes()).hexdigest()}  {source.name}", record)
        self.assertEqual(len(record), len(sources))


if __name__ == "__main__":
    unittest.main()
