"""Hidden-session tool tests: what tools/stage refuses before it starts anything.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

No session is started here: each case is an `up` that must fail while reading its options, so
neither sway nor a namespace is needed, and the directory the tool keeps its sessions in must
stay unmade.
"""

import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT / "tools" / "stage"


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class StageOptions(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-stage-options-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.kept = self.tmp / "stage"

    def stage(self, *args):
        run = subprocess.run(["bash", str(STAGE), *args], capture_output=True, text=True, timeout=30,
                             env={"PATH": "/usr/bin:/bin", "HOME": str(self.tmp), "LCARS_STAGE_DIR": str(self.kept),
                                  "XDG_RUNTIME_DIR": str(self.tmp)})
        return run.returncode, run.stdout, run.stderr

    def refused(self, *args, command=("up",)):
        status, out, err = self.stage(*command, *args)
        self.assertEqual((status, out), (1, ""), err)
        self.assertFalse(self.kept.exists(), "a refused `up` must start nothing")
        self.assertEqual([entry.name for entry in self.tmp.iterdir()], [], "a refused `up` must leave nothing behind")
        return err

    def test_the_services_that_suspend_and_power_off_are_refused(self):
        for name in ("org.freedesktop.login1", "org.freedesktop.systemd1"):
            with self.subTest(name=name):
                self.assertIn("suspend or power off", self.refused("--bus", name))
                self.assertIn("suspend or power off", self.refused("--bus", "org.freedesktop.UPower", "--bus", name))

    def test_a_bus_name_must_look_like_one(self):
        for name in ("", "UPower", "org.freedesktop.", ".org.freedesktop", "org..UPower", "org.freedesktop.UPower --own=x",
                     "--talk=org.freedesktop.login1", "org.freedesktop.*", "org.freedesktop.UPower\norg.freedesktop.login1",
                     "1org.x"):
            with self.subTest(name=name):
                self.assertIn("--bus takes the name of a system bus service", self.refused("--bus", name))

    def test_bus_with_no_name_after_it(self):
        self.assertIn("--bus takes the name of a system bus service", self.refused("--offline", "--bus"))

    def test_outputs_takes_one_to_four(self):
        for count in ("", "0", "5", "12", "two", "-1", "2 ", "1\n2"):
            with self.subTest(count=count):
                self.assertIn("--outputs takes 1, 2, 3, or 4", self.refused("--outputs", count))
        self.assertIn("--outputs takes 1, 2, 3, or 4", self.refused("--offline", "--outputs"))
        self.assertIn("--outputs takes 1, 2, 3, or 4", self.refused("--outputs", "5", command=("try", "lcars")))

    def test_plan_prints_what_adds_each_output_beside_the_one_before(self):
        status, out, err = self.stage("plan", "--outputs", "3", "--size", "1920x1080")
        self.assertEqual((status, out.splitlines()), (0, [
            "create_output", "output HEADLESS-2 resolution 1920x1080 position 1920 0",
            "create_output", "output HEADLESS-3 resolution 1920x1080 position 3840 0"]), err)
        four = self.stage("plan", "--outputs", "4", "--size", "100x50")[1].splitlines()
        self.assertEqual((len(four), four[-1]), (6, "output HEADLESS-4 resolution 100x50 position 300 0"))
        self.assertEqual(self.stage("plan", "--outputs", "1")[1], "")
        self.assertFalse(self.kept.exists())

    def test_a_size_that_is_not_width_by_height_is_refused(self):
        for size in ("wide", "1920", "1920x", "x1080", "1920 x 1080"):
            with self.subTest(size=size):
                self.assertIn("--size takes WIDTHxHEIGHT", self.refused("--size", size))

    def test_try_says_which_option_lacks_its_value(self):
        for option in ("--bus", "--overlay", "--outputs", "--size"):
            with self.subTest(option=option):
                self.assertIn(f"try: {option} needs a value", self.refused(option, command=("try", "lcars")))

    def test_try_passes_a_refused_bus_name_on_to_up(self):
        self.assertIn("suspend or power off", self.refused("--bus", "org.freedesktop.login1", command=("try", "lcars")))

    def test_an_unknown_option_is_refused(self):
        self.assertIn("unknown option --buss", self.refused("--buss", "org.freedesktop.UPower"))


if __name__ == "__main__":
    unittest.main()
