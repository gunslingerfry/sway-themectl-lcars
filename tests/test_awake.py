"""Awake block tests: its limits, their order, and what it shows, in Awake.js, run with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Skipped when node is not installed.
"""

import json
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
AWAKE = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Awake.js"
NODE = shutil.which("node")

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results. JSON has no NaN or Infinity: the strings "NaN" and
# "Infinity" stand for them in the arguments.
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const special = { "NaN": NaN, "Infinity": Infinity };
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args.map(a => a in special ? special[a] : a)))));
"""

MINUTE = 60000
DEFAULT = [0, 30, 60, 120]


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipUnless(NODE, "node is not installed")
class Awake(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(AWAKE)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_limits_default_without_a_usable_list(self):
        for value in [None, "30", {}, [], ["30", None, -1, 10081, "NaN", "Infinity", True]]:
            self.assertEqual(self.call("limits", value), DEFAULT, value)

    def test_limits_keep_their_order_and_drop_repeats_and_strays(self):
        self.assertEqual(self.call("limits", [90, 0, "15", 90, 2.5, -5, 10080]), [90, 0, 2.5, 10080])

    def test_refusal_names_what_is_wrong(self):
        self.assertEqual(self.calls(["refusal", 0], ["refusal", 10080], ["refusal", 0.1]), ["", "", ""])
        for bad in [-1, 10080.5, "NaN", "Infinity", "5"]:
            self.assertNotEqual(self.call("refusal", bad), "", bad)

    def test_a_right_click_starts_at_the_first_limit_while_off(self):
        self.assertEqual(self.calls(["nextIndex", 4, 2, False], ["nextIndex", 4, -1, False]), [0, 0])

    def test_a_right_click_steps_on_and_comes_round(self):
        self.assertEqual(self.calls(*[["nextIndex", 4, i, True] for i in range(4)]), [1, 2, 3, 0])
        self.assertEqual(self.call("nextIndex", 1, 0, True), 0)

    def test_a_limit_from_outside_the_list_steps_to_the_first(self):
        self.assertEqual(self.call("nextIndex", 4, -1, True), 0)

    def test_left_counts_down_and_stops_at_zero(self):
        self.assertEqual(self.calls(["left", 1000 + 30 * MINUTE, 1000], ["left", 1000, 5000], ["left", 0, 5000]),
                         [1800, 0, -1])

    def test_the_clock_rounds_up_to_the_minute(self):
        self.assertEqual(self.calls(["clock", 1], ["clock", 60], ["clock", 61], ["clock", 3599], ["clock", 3600],
                                    ["clock", 7200], ["clock", 3 * 3600 + 5 * 60]),
                         ["0:01", "0:01", "0:02", "1:00", "1:00", "2:00", "3:05"])

    def test_the_tick_waits_for_the_next_whole_minute(self):
        self.assertEqual(self.calls(["untilChange", 30 * MINUTE, 0], ["untilChange", 30 * MINUTE, 1000],
                                    ["untilChange", 5000, 0], ["untilChange", 5000, 5000], ["untilChange", 5000, 9000]),
                         [MINUTE, MINUTE - 1000, 5000, 0, 0])

    def test_the_reading(self):
        self.assertEqual(self.calls(["reading", False, -1, "ON", "OFF"], ["reading", False, 300, "ON", "OFF"],
                                    ["reading", True, -1, "ON", "OFF"], ["reading", True, 2700, "ON", "OFF"],
                                    ["reading", True, 0, "ON", "OFF"]),
                         ["OFF", "OFF", "ON", "0:45", "0:00"])

    def test_the_meter_is_the_share_left(self):
        self.assertEqual(self.calls(["level", False, 900, 30], ["level", True, -1, 0], ["level", True, 900, 30],
                                    ["level", True, 0, 30], ["level", True, 9000, 30]),
                         [0, 100, 50, 0, 100])

    def test_the_snapshot(self):
        told = self.calls(["snapshot", False, 0, -1, DEFAULT], ["snapshot", True, 0, -1, DEFAULT],
                          ["snapshot", True, 30, 1799.2, DEFAULT])
        self.assertEqual([json.loads(s) for s in told],
                         [{"on": False, "limit": 0, "left": None, "limits": DEFAULT},
                          {"on": True, "limit": 0, "left": None, "limits": DEFAULT},
                          {"on": True, "limit": 30, "left": 1800, "limits": DEFAULT}])


if __name__ == "__main__":
    unittest.main()
