"""Timer block tests: the countdown's rules in Modules/Countdown.js, run with node.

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
COUNTDOWN = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "Countdown.js"
NODE = shutil.which("node")
MINUTE = 60000
NOW = 1_800_000_000_000
DEFAULT = 25 * MINUTE

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results.
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args) ?? null)));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def idle(length=0):
    return {"phase": "idle", "length": length, "total": 0, "ends": 0, "left": 0}


def running(total, ends):
    return {"phase": "running", "length": 0, "total": total, "ends": ends, "left": 0}


def paused(total, left):
    return {"phase": "paused", "length": 0, "total": total, "ends": 0, "left": left}


@unittest.skipUnless(NODE, "node is not installed")
class Countdown(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(COUNTDOWN)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_the_clock_is_minutes_and_seconds_and_hours_from_an_hour(self):
        self.assertEqual(self.calls(["clock", 25 * MINUTE], ["clock", 5000], ["clock", 0], ["clock", 3600000],
                                    ["clock", 3600000 + 65000], ["clock", -10]),
                         ["25:00", "0:05", "0:00", "1:00:00", "1:01:05", "0:00"])

    def test_a_part_of_a_second_counts_as_a_whole_one(self):
        self.assertEqual(self.calls(["clock", 1], ["clock", 59001], ["clock", 59999]), ["0:01", "1:00", "1:00"])

    def test_a_press_starts_the_default_length_and_then_pauses_and_resumes(self):
        started = self.call("press", idle(), NOW, DEFAULT)
        self.assertEqual(started, running(DEFAULT, NOW + DEFAULT))
        held = self.call("press", started, NOW + 10 * MINUTE, DEFAULT)
        self.assertEqual(held, paused(DEFAULT, 15 * MINUTE))
        self.assertEqual(self.call("press", held, NOW + 60 * MINUTE, DEFAULT), running(DEFAULT, NOW + 75 * MINUTE))

    def test_a_press_clears_a_timer_that_is_done(self):
        self.assertEqual(self.call("press", {**running(DEFAULT, NOW), "phase": "done"}, NOW, DEFAULT), idle())

    def test_start_takes_minutes_or_the_idle_length(self):
        self.assertEqual(self.calls(["start", idle(), 5, NOW, DEFAULT], ["start", idle(7 * MINUTE), 0, NOW, DEFAULT],
                                    ["start", idle(), -3, NOW, DEFAULT], ["start", idle(), 0.5, NOW, DEFAULT]),
                         [running(5 * MINUTE, NOW + 5 * MINUTE), running(7 * MINUTE, NOW + 7 * MINUTE),
                          running(DEFAULT, NOW + DEFAULT), running(MINUTE // 2, NOW + MINUTE // 2)])

    def test_no_run_is_longer_than_a_day(self):
        self.assertEqual(self.call("start", idle(), 100000, NOW, DEFAULT)["total"], 24 * 60 * MINUTE)

    def test_pause_and_resume_refuse_the_wrong_phase(self):
        self.assertEqual(self.calls(["pause", idle(), NOW], ["resume", running(DEFAULT, NOW + 1), NOW]), [None, None])

    def test_the_wheel_sets_an_idle_length_of_at_least_a_minute(self):
        self.assertEqual(self.calls(["add", idle(), 1, NOW, DEFAULT], ["add", idle(), -30, NOW, DEFAULT],
                                    ["remaining", idle(26 * MINUTE), NOW, DEFAULT]),
                         [idle(26 * MINUTE), idle(MINUTE), 26 * MINUTE])

    def test_adding_to_a_run_moves_its_end_and_its_total(self):
        self.assertEqual(self.call("add", running(DEFAULT, NOW + 10 * MINUTE), 5, NOW, DEFAULT),
                         running(30 * MINUTE, NOW + 15 * MINUTE))
        self.assertEqual(self.call("add", paused(DEFAULT, 10 * MINUTE), -1, NOW, DEFAULT), paused(24 * MINUTE, 9 * MINUTE))

    def test_taking_away_all_that_is_left_stops_it(self):
        self.assertEqual(self.call("add", running(DEFAULT, NOW + 30000), -1, NOW, DEFAULT), idle())

    def test_an_amount_that_is_no_number_adds_nothing(self):
        for amount in (None, "soon"):       # JSON has no NaN; these become NaN in the arithmetic
            with self.subTest(amount=amount):
                self.assertIsNone(self.call("add", running(DEFAULT, NOW + 10 * MINUTE), amount, NOW, DEFAULT))

    def test_nothing_is_added_to_a_timer_that_is_done(self):
        self.assertIsNone(self.call("add", {**running(DEFAULT, NOW), "phase": "done"}, 1, NOW, DEFAULT))

    def test_the_share_left_is_empty_while_idle_and_when_done(self):
        self.assertEqual(self.calls(["share", idle(), NOW, DEFAULT], ["share", running(DEFAULT, NOW + DEFAULT // 4), NOW, DEFAULT],
                                    ["share", {**running(DEFAULT, NOW), "phase": "done"}, NOW, DEFAULT]),
                         [0, 25, 0])

    def test_a_run_is_due_at_its_end(self):
        self.assertEqual(self.calls(["due", running(DEFAULT, NOW), NOW - 1], ["due", running(DEFAULT, NOW), NOW],
                                    ["due", paused(DEFAULT, 0), NOW]),
                         [False, True, False])

    def test_the_tick_lands_just_past_the_next_second(self):
        self.assertEqual(self.calls(["nextTick", running(DEFAULT, NOW + 2300), NOW], ["nextTick", running(DEFAULT, NOW + 2000), NOW],
                                    ["nextTick", paused(DEFAULT, 5000), NOW]),
                         [305, 1005, 0])

    def test_the_wheel_counts_notches_and_carries_a_touchpad_remainder(self):
        self.assertEqual(self.calls(["wheel", 0, 120], ["wheel", 0, -240], ["wheel", 0, 40], ["wheel", 80, 50], ["wheel", -100, -30]),
                         [{"steps": 1, "rest": 0}, {"steps": -2, "rest": 0}, {"steps": 0, "rest": 40},
                          {"steps": 1, "rest": 10}, {"steps": -1, "rest": -10}])

    def test_a_saved_run_comes_back_with_its_end(self):
        text = self.call("serialise", running(DEFAULT, NOW + 1234))
        self.assertEqual(self.call("parse", text), running(DEFAULT, NOW + 1234))
        self.assertEqual(self.call("parse", self.call("serialise", paused(DEFAULT, 9000))), paused(DEFAULT, 9000))

    def test_a_bad_file_is_an_idle_timer(self):
        self.assertEqual(self.calls(["parse", "not json"], ["parse", "null"], ["parse", '{"phase": "running", "total": "x"}'],
                                    ["parse", '{"phase": "paused", "total": 60000, "left": 1e12}']),
                         [idle(), idle(), idle(), paused(MINUTE, MINUTE)])

    def test_describe_gives_the_phase_and_the_seconds(self):
        self.assertEqual(json.loads(self.call("describe", running(DEFAULT, NOW + 61500), NOW, DEFAULT)),
                         {"phase": "running", "left": 62, "total": 1500, "clock": "1:02"})
        self.assertEqual(json.loads(self.call("describe", idle(), NOW, DEFAULT)),
                         {"phase": "idle", "left": 1500, "total": 1500, "clock": "25:00"})


if __name__ == "__main__":
    unittest.main()
