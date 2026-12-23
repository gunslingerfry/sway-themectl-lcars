"""Timer block tests: the countdown's rules in Modules/Countdown.js, run with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Skipped when node is not installed.
"""

import json
import re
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


def running(total, ends, length=None):
    """A run of `total`; `length` is what it was started with, when time was added or taken since."""
    return {"phase": "running", "length": total if length is None else length, "total": total, "ends": ends, "left": 0}


def paused(total, left, length=None):
    return {"phase": "paused", "length": total if length is None else length, "total": total, "ends": 0, "left": left}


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
        self.assertEqual(self.call("press", {**running(DEFAULT, NOW), "phase": "done"}, NOW, DEFAULT), idle(DEFAULT))

    def test_start_takes_minutes_or_the_idle_length(self):
        self.assertEqual(self.calls(["start", idle(), 5, NOW, DEFAULT], ["start", idle(7 * MINUTE), 0, NOW, DEFAULT],
                                    ["start", idle(), -3, NOW, DEFAULT], ["start", idle(), 0.5, NOW, DEFAULT]),
                         [running(5 * MINUTE, NOW + 5 * MINUTE), running(7 * MINUTE, NOW + 7 * MINUTE),
                          running(DEFAULT, NOW + DEFAULT), running(MINUTE // 2, NOW + MINUTE // 2)])

    def test_no_run_is_longer_than_a_day(self):
        self.assertEqual(self.call("start", idle(), 100000, NOW, DEFAULT)["total"], 24 * 60 * MINUTE)

    def test_pause_and_resume_refuse_the_wrong_phase(self):
        self.assertEqual(self.calls(["pause", idle(), NOW], ["resume", running(DEFAULT, NOW + 1), NOW]), [None, None])

    def test_adding_sets_an_idle_length_of_at_least_ten_seconds(self):
        self.assertEqual(self.calls(["add", idle(), 1, NOW, DEFAULT], ["add", idle(), -30, NOW, DEFAULT],
                                    ["remaining", idle(26 * MINUTE), NOW, DEFAULT]),
                         [idle(26 * MINUTE), idle(10000), 26 * MINUTE])

    def test_the_length_it_was_started_with_is_what_it_goes_back_to(self):
        run = self.call("start", idle(), 1, NOW, DEFAULT)
        self.assertEqual(run, running(MINUTE, NOW + MINUTE))
        self.assertEqual(self.calls(["stop", run], ["press", self.call("finish", run), NOW + MINUTE, DEFAULT],
                                    ["stop", self.call("pause", run, NOW + 5)], ["stop", idle(3 * MINUTE)], ["stop"]),
                         [idle(MINUTE), idle(MINUTE), idle(MINUTE), idle(3 * MINUTE), idle()])
        longer = self.call("add", run, 5, NOW, DEFAULT)                 # time added to a run is not its length
        self.assertEqual(longer, running(6 * MINUTE, NOW + 6 * MINUTE, MINUTE))
        self.assertEqual(self.call("stop", longer), idle(MINUTE))
        self.assertEqual(self.call("press", idle(MINUTE), NOW, DEFAULT), running(MINUTE, NOW + MINUTE))
        self.assertEqual(self.call("start", run, 0, NOW + 9, DEFAULT), running(MINUTE, NOW + 9 + MINUTE))

    def test_a_control_steps_by_what_fits_the_time(self):
        self.assertEqual(self.calls(["stepFrom", 50000, False], ["stepFrom", MINUTE, False], ["stepFrom", MINUTE, True],
                                    ["stepFrom", 5 * MINUTE, False], ["stepFrom", 5 * MINUTE, True],
                                    ["stepFrom", 30 * MINUTE, False], ["stepFrom", 30 * MINUTE, True], ["stepFrom", 90 * MINUTE, True]),
                         [10000, 30000, 10000, MINUTE, 30000, 5 * MINUTE, MINUTE, 5 * MINUTE])

    def test_the_tabs_and_the_wheel_move_an_idle_length_in_whole_steps(self):
        def length(start, notches):
            return self.call("nudge", idle(start), notches, NOW, DEFAULT)["length"]

        self.assertEqual([length(0, 1), length(0, -1), length(5 * MINUTE, -1), length(MINUTE, -1), length(50000, 1),
                          length(MINUTE, 1), length(29 * MINUTE, 2), length(10000, -1), length(10000, -5)],
                         [26 * MINUTE, 24 * MINUTE, 270000, 50000, MINUTE, 90000, 35 * MINUTE, 10000, 10000])
        self.assertEqual(length(25 * MINUTE + 17000, 1), 26 * MINUTE)          # an odd length lands on a whole step
        self.assertEqual(length(25 * MINUTE + 17000, -1), 25 * MINUTE)
        self.assertEqual(length(0, -24), 3 * MINUTE)                           # twenty minutes down to five, then four half minutes
        self.assertEqual(length(MINUTE, 0), MINUTE)

    def test_the_tabs_and_the_wheel_move_a_runs_time_left_with_its_total(self):
        run = running(MINUTE, NOW + MINUTE)
        self.assertEqual(self.call("nudge", run, 1, NOW, DEFAULT), running(90000, NOW + 90000, MINUTE))
        self.assertEqual(self.call("nudge", run, -1, NOW + 30000, DEFAULT), running(50000, NOW + 50000, MINUTE))
        self.assertEqual(self.call("nudge", paused(MINUTE, 20000), 2, NOW, DEFAULT), paused(80000, 40000, MINUTE))
        self.assertEqual(self.call("nudge", run, -9, NOW, DEFAULT), idle(MINUTE))          # all it had left: stopped

    def test_nothing_steps_a_timer_that_is_done_or_by_what_is_no_number(self):
        self.assertIsNone(self.call("nudge", {**running(DEFAULT, NOW), "phase": "done"}, 1, NOW, DEFAULT))
        for notches in (None, "up"):
            with self.subTest(notches=notches):
                self.assertIsNone(self.call("nudge", idle(), notches, NOW, DEFAULT))

    def test_adding_to_a_run_moves_its_end_and_its_total(self):
        self.assertEqual(self.call("add", running(DEFAULT, NOW + 10 * MINUTE), 5, NOW, DEFAULT),
                         running(30 * MINUTE, NOW + 15 * MINUTE, DEFAULT))
        self.assertEqual(self.call("add", paused(DEFAULT, 10 * MINUTE), -1, NOW, DEFAULT), paused(24 * MINUTE, 9 * MINUTE, DEFAULT))

    def test_taking_away_all_that_is_left_stops_it(self):
        self.assertEqual(self.call("add", running(DEFAULT, NOW + 30000), -1, NOW, DEFAULT), idle(DEFAULT))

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
        kept = running(6 * MINUTE, NOW + 99, MINUTE)
        self.assertEqual(self.call("parse", self.call("serialise", kept)), kept)

    def test_a_paused_and_a_done_timer_keep_a_length_that_is_not_their_total(self):
        held = paused(6 * MINUTE, 9000, MINUTE)
        done = {**running(6 * MINUTE, NOW, MINUTE), "phase": "done"}
        self.assertEqual(self.call("parse", self.call("serialise", held)), held)
        self.assertEqual(self.call("parse", self.call("serialise", done)), done)
        self.assertEqual(self.call("stop", self.call("parse", self.call("serialise", held))), idle(MINUTE))

    def test_a_step_takes_no_idle_length_past_a_day(self):
        day = 24 * 60 * MINUTE
        self.assertEqual(self.calls(["nudge", idle(day), 1, NOW, DEFAULT], ["nudge", idle(day - MINUTE), 3, NOW, DEFAULT]),
                         [idle(day), idle(day)])

    def test_no_idle_length_is_under_ten_seconds_whatever_it_was_started_with(self):
        run = self.call("start", idle(), 0.1, NOW, DEFAULT)
        self.assertEqual(run, running(6000, NOW + 6000))
        self.assertEqual(self.calls(["stop", run], ["press", self.call("finish", run), NOW + 6000, DEFAULT]), [idle(10000), idle(10000)])
        self.assertEqual(self.call("parse", json.dumps({"phase": "idle", "length": 3000})), idle(10000))

    def test_an_idle_timer_keeps_its_length_in_the_file(self):
        self.assertEqual(self.call("parse", self.call("serialise", idle(MINUTE))), idle(MINUTE))
        self.assertEqual(self.call("parse", self.call("serialise", idle())), idle())

    def test_a_file_from_before_the_length_was_kept_still_reads(self):
        # An idle one starts the default length; a run, which had no length of its own then, goes back to its total.
        self.assertEqual(self.calls(["parse", json.dumps({"phase": "running", "total": 35 * MINUTE, "ends": NOW + 5, "left": 0})],
                                    ["parse", json.dumps({"phase": "paused", "total": 35 * MINUTE, "ends": 0, "left": 7000})],
                                    ["parse", json.dumps({"phase": "idle", "total": 0, "ends": 0, "left": 0})]),
                         [running(35 * MINUTE, NOW + 5), paused(35 * MINUTE, 7000), idle()])

    def test_a_bad_file_is_an_idle_timer(self):
        self.assertEqual(self.calls(["parse", "not json"], ["parse", "null"], ["parse", '{"phase": "running", "total": "x"}'],
                                    ["parse", '{"phase": "paused", "total": 60000, "left": 1e12}']),
                         [idle(), idle(), idle(), paused(MINUTE, MINUTE)])

    def test_describe_gives_the_phase_and_the_seconds(self):
        self.assertEqual(json.loads(self.call("describe", running(DEFAULT, NOW + 61500), NOW, DEFAULT)),
                         {"phase": "running", "left": 62, "total": 1500, "clock": "1:02"})
        self.assertEqual(json.loads(self.call("describe", idle(), NOW, DEFAULT)),
                         {"phase": "idle", "left": 1500, "total": 1500, "clock": "25:00"})



class TheBlockIsJoinedToTheFrame(unittest.TestCase):
    """That the parts are joined; what only a running frame shows was tried in a hidden session, with clicks."""

    SHELL = COUNTDOWN.parents[1]

    def read(self, *parts):
        return self.SHELL.joinpath(*parts).read_text(encoding="utf-8")

    def test_the_frame_keeps_two_timers_each_with_its_own_file(self):
        state = self.read("TimerState.qml")
        self.assertIn("    readonly property TimerUnit first: TimerUnit {}\n", state)
        self.assertIn('    readonly property TimerUnit second: TimerUnit {\n        key: "2"\n        tag: "II"\n    }\n', state)
        self.assertIn("TimerUnit 1.0 TimerUnit.qml\n", self.read("qmldir"))
        unit = self.read("TimerUnit.qml")
        self.assertIn('readonly property string path: stateDir + "/timer" + (key === "" ? "" : "-" + key) + ".json"\n', unit)

    def test_each_timer_has_the_same_commands_under_its_own_name(self):
        state = self.read("TimerState.qml")
        handlers = state.split("    IpcHandler {")[1:]
        self.assertEqual([re.search(r'target: "(\w+)"', h)[1] for h in handlers], ["timer", "timer2"])
        for handler, unit in zip(handlers, ("first", "second")):
            with self.subTest(unit=unit):
                self.assertEqual(re.findall(r"function (\w+)\(([^)]*)\): string", handler),
                                 [("start", "minutes: real"), ("stop", ""), ("pause", ""), ("resume", ""), ("add", "minutes: real"), ("get", "")])
                self.assertEqual(set(re.findall(r"return root\.(\w+)\.", handler)), {unit})

    def test_a_timer_is_saved_at_a_change_and_never_as_it_counts(self):
        unit = self.read("TimerUnit.qml")
        change = unit[unit.index("    function change("):unit.index("    // A run of")]
        self.assertIn("        save();\n        follow();\n", change)
        tick = unit[unit.index("    Timer {"):unit.index("    Process {")]
        self.assertNotIn("save", tick)
        self.assertIn("return change(Countdown.stop(current), \"\");", unit)       # the length goes back with it

    def test_the_tabs_and_the_wheel_step_the_timer_they_are_on(self):
        unit = self.read("TimerUnit.qml")
        self.assertIn("return change(Countdown.nudge(current, notches, Date.now(), fallback), ", unit)
        self.assertRegex(unit, r"function wheel\(delta\) \{[^}]*if \(turned\.steps !== 0\) \{\n\s+nudge\(turned\.steps\);")
        cell = self.read("Modules", "TimerCell.qml")
        for line in ("onClicked: unit.press()", "onRightClicked: unit.stop()", "onWheel: delta => unit.wheel(delta)", "level: unit.share"):
            self.assertIn("    " + line + "\n", cell)
        self.assertIn("        onClicked: root.unit.nudge(notch)\n", cell)
        self.assertRegex(cell, r"Tab \{\n            id: more\n\n            height: [^\n]+\n            notch: 1\n")
        self.assertRegex(cell, r"Tab \{\n            id: less\n\n            y: more\.height\n            height: [^\n]+\n            notch: -1\n")
        self.assertIn('        enabled: root.phase !== "done"\n', cell)                  # a click anywhere clears a timer that is done

    def test_the_tabs_stand_in_the_content_room_at_the_end_away_from_the_label(self):
        cell = self.read("Modules", "TimerCell.qml")
        tabs = cell[cell.index("    // The tabs, in the room"):]
        self.assertIn("        x: root.labelItem.x + root.labelItem.width / 2 > root.width / 2 ? 0 : parent.width - width\n", tabs)
        self.assertIn("        height: parent.height\n", tabs)
        self.assertNotRegex(tabs, r"(width|height): [^\n]*root\.(width|height)")        # a theme may inset a block's content
        self.assertIn("        width: parent.width\n", cell[cell.index("    component Tab"):cell.index("    // The tabs, in the room")])

    def test_the_second_timer_is_told_apart_without_a_digit(self):
        """A gauge's label takes its first number for the reading, to fit it."""
        self.assertIn('        key: "2"\n        tag: "II"\n', self.read("TimerState.qml"))
        self.assertIn('    name: unit.tag === "" ? "TIMER" : "TIMER " + unit.tag\n', self.read("Modules", "TimerCell.qml"))
        self.assertIn('Theme.relabel("Timer") + (tag === "" ? "" : " " + tag)', self.read("TimerUnit.qml"))

    def test_a_wide_block_shows_both_timers_and_a_strip_reads_one(self):
        block = self.read("Modules", "Countdown.qml")
        self.assertIn('    readonly property bool pair: which === "" && width >= Theme.geometry("W") * 0.75\n', block)
        self.assertIn('        unit: root.which === "2" ? TimerState.second : TimerState.first\n', block)
        self.assertIn("        visible: root.pair\n", block)
        self.assertIn('    readonly property var lead: pair && one.phase === "idle" && two.phase !== "idle" ? two : one\n', block)
        for member in ("property bool available: true", "readonly property bool quiet: one.quiet && (!pair || two.quiet)",
                       "readonly property string line: lead.said", "readonly property real level: lead.level",
                       "readonly property color fill: lead.fill", "implicitHeight: one.implicitHeight",
                       "onClicked: lead.clicked()", "onRightClicked: lead.rightClicked()", "onWheel: delta => lead.wheel(delta)"):
            self.assertIn("    " + member + "\n", block)
        self.assertIn('"timer": { "source": "../Modules/Countdown.qml", "color": "calm", "argProperty": "which" },',
                      self.read("Frame", "Blocks.js"))

    def test_a_strip_is_told_that_a_timer_is_paused(self):
        """The cells of a pair are narrow and leave HOLD out of their reading; on a strip it stands for the name."""
        cell = self.read("Modules", "TimerCell.qml")
        self.assertIn('    readonly property string said: phase === "paused" ? Theme.label("timer_paused", "HOLD") + " " + unit.clock\n'
                      '        : Theme.relabel(name) + " " + root.reading\n', cell)


if __name__ == "__main__":
    unittest.main()
