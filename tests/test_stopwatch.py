"""Stopwatch block tests: the count's rules in Modules/Stopwatch.js, run with node, and how the
block is joined to the frame.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The rules are skipped when node is not installed.
"""

import json
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
SHELL = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars"
STOPWATCH = SHELL / "Modules" / "Stopwatch.js"
NODE = shutil.which("node")
SECOND = 1000
MINUTE = 60000
NOW = 1_800_000_000_000
LONGEST = 100 * 60 * MINUTE - SECOND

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

IDLE = {"phase": "idle", "since": 0, "kept": 0}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def running(since, kept=0):
    return {"phase": "running", "since": since, "kept": kept}


def paused(kept):
    return {"phase": "paused", "since": 0, "kept": kept}


@unittest.skipUnless(NODE, "node is not installed")
class Stopwatch(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(STOPWATCH)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_the_clock_is_the_whole_seconds_counted(self):
        self.assertEqual(self.calls(["clock", 0], ["clock", 999], ["clock", 1000], ["clock", 59999], ["clock", MINUTE],
                                    ["clock", 3600000], ["clock", 3600000 + 65999], ["clock", -10]),
                         ["0:00", "0:00", "0:01", "0:59", "1:00", "1:00:00", "1:01:05", "0:00"])

    def test_a_press_starts_it_and_then_pauses_and_resumes(self):
        started = self.call("press", IDLE, NOW)
        self.assertEqual(started, running(NOW))
        held = self.call("press", started, NOW + 90 * SECOND)
        self.assertEqual(held, paused(90 * SECOND))
        again = self.call("press", held, NOW + 10 * MINUTE)
        self.assertEqual(again, running(NOW + 10 * MINUTE, 90 * SECOND))
        self.assertEqual(self.call("elapsed", again, NOW + 10 * MINUTE + 30 * SECOND), 2 * MINUTE)

    def test_what_is_counted_is_the_run_on_top_of_what_was_kept(self):
        self.assertEqual(self.calls(["elapsed", IDLE, NOW], ["elapsed", running(NOW), NOW], ["elapsed", running(NOW), NOW + 1500],
                                    ["elapsed", running(NOW, 4000), NOW + 1500], ["elapsed", paused(4000), NOW + 99999]),
                         [0, 0, 1500, 5500, 4000])

    def test_a_clock_set_back_counts_nothing_for_that_stretch(self):
        self.assertEqual(self.call("elapsed", running(NOW, 4000), NOW - 60 * MINUTE), 4000)

    def test_it_counts_no_further_than_its_longest(self):
        self.assertEqual(self.calls(["elapsed", running(NOW), NOW + 10 * LONGEST], ["clock", LONGEST],
                                    ["nextTick", running(NOW), NOW + 10 * LONGEST]), [LONGEST, "99:59:59", 0])

    def test_start_is_from_zero_whatever_it_was_doing(self):
        self.assertEqual(self.call("start", NOW), running(NOW))

    def test_pause_and_resume_refuse_the_wrong_phase(self):
        self.assertEqual(self.calls(["pause", IDLE, NOW], ["pause", paused(5), NOW], ["resume", IDLE, NOW],
                                    ["resume", running(NOW), NOW]), [None, None, None, None])

    def test_stop_clears_it(self):
        self.assertEqual(self.call("stop"), IDLE)

    def test_the_meter_fills_once_a_minute_and_is_empty_while_idle(self):
        self.assertEqual(self.calls(["share", IDLE, NOW], ["share", running(NOW), NOW], ["share", running(NOW), NOW + 15 * SECOND],
                                    ["share", running(NOW), NOW + 75 * SECOND], ["share", paused(30 * SECOND), NOW]),
                         [0, 0, 25, 25, 50])

    def test_the_tick_lands_just_past_the_next_second_counted(self):
        self.assertEqual(self.calls(["nextTick", running(NOW), NOW], ["nextTick", running(NOW), NOW + 400],
                                    ["nextTick", running(NOW, 250), NOW], ["nextTick", paused(250), NOW], ["nextTick", IDLE, NOW]),
                         [1005, 605, 755, 0, 0])

    def test_a_saved_count_comes_back_as_it_was(self):
        for state in (running(NOW, 1234), paused(90 * SECOND), IDLE):
            with self.subTest(state=state):
                self.assertEqual(self.call("parse", self.call("serialise", state)), state)

    def test_a_bad_file_is_an_idle_stopwatch(self):
        for text in ("", "nonsense", "null", "[]", "7", '{"phase": "running"}', '{"phase": "running", "since": "soon"}',
                     '{"phase": "running", "since": -5}', '{"phase": "done", "since": 5, "kept": 5}'):
            with self.subTest(text=text):
                self.assertEqual(self.call("parse", text), IDLE)
        self.assertEqual(self.call("parse", '{"phase": "paused", "kept": 1e99}'), paused(LONGEST))
        self.assertEqual(self.call("parse", '{"phase": "paused", "kept": -3}'), paused(0))

    def test_describe_gives_the_phase_and_the_seconds(self):
        self.assertEqual(json.loads(self.call("describe", running(NOW, 500), NOW + 61 * SECOND)),
                         {"phase": "running", "elapsed": 61, "clock": "1:01"})
        self.assertEqual(json.loads(self.call("describe", IDLE, NOW)), {"phase": "idle", "elapsed": 0, "clock": "0:00"})


class TheBlockIsJoinedToTheFrame(unittest.TestCase):
    """That the parts are joined; what only a running frame shows was tried in a hidden session."""

    def read(self, *parts):
        return SHELL.joinpath(*parts).read_text(encoding="utf-8")

    def test_the_layout_name_leads_to_the_block(self):
        self.assertIn('"stopwatch": { "source": "../Modules/Stopwatch.qml", "color": "calm" },', self.read("Frame", "Blocks.js"))

    def test_the_state_is_a_singleton_made_at_start(self):
        self.assertIn("singleton StopwatchState 1.0 StopwatchState.qml\n", self.read("qmldir"))
        self.assertRegex(self.read("shell.qml"), r"readonly property var stopwatch: StopwatchState\n")

    def test_the_block_shows_the_state_and_its_clicks_reach_it(self):
        block = self.read("Modules", "Stopwatch.qml")
        for line in ("level: StopwatchState.share", "onClicked: StopwatchState.press()", "onRightClicked: StopwatchState.stop()",
                     'quiet: phase === "idle"'):
            self.assertIn("    " + line + "\n", block)
        self.assertRegex(block, r'reading: phase === "paused" && !narrow \? StopwatchState\.clock \+ " " \+ [^\n]+ : StopwatchState\.clock\n')

    def test_the_commands_are_start_stop_pause_resume_and_get(self):
        state = self.read("StopwatchState.qml")
        handler = state[state.index('target: "stopwatch"'):]
        self.assertEqual(re.findall(r"function (\w+)\(\): string", handler), ["start", "stop", "pause", "resume", "get"])

    def test_the_state_is_saved_at_a_change_and_never_as_it_counts(self):
        state = self.read("StopwatchState.qml")
        change = state[state.index("    function change("):state.index("    // From zero")]
        self.assertIn("        save();\n        follow();\n", change)
        tick = state[state.index("    Timer {"):state.index("    Process {")]
        self.assertNotIn("save", tick)


class AStripsClosedBlockIsAChip(unittest.TestCase):
    """A closed block on a strip is marked `raised`; hairline, which draws bar pieces in lines, draws that heavier."""

    ROOT = Path(__file__).resolve().parents[1]

    def test_the_one_line_piece_is_raised_and_both_blocks_have_the_member(self):
        self.assertIn("    raised: true\n", (SHELL / "Frame" / "OneLine.qml").read_text(encoding="utf-8"))
        for theme in ("lcars", "hairline"):
            with self.subTest(theme=theme):
                block = (self.ROOT / theme / "quickshell" / "lcars" / "Frame" / "Block.qml").read_text(encoding="utf-8")
                self.assertIn("    property bool raised: false\n", block)

    def test_hairlines_gauge_gives_a_strip_its_reading_and_not_the_item_that_draws_it(self):
        cell = (self.ROOT / "hairline" / "quickshell" / "lcars" / "Sidebar" / "MeterCell.qml").read_text(encoding="utf-8")
        self.assertIn("            id: reading\n", cell)       # the Text that a bare `reading` would name
        self.assertIn('readonly property string line: (Theme.relabel(name) + " " + root.reading).trim()\n', cell)

    def test_hairline_washes_it_closes_its_ends_and_sets_its_label_heavier(self):
        block = (self.ROOT / "hairline" / "quickshell" / "lcars" / "Frame" / "Block.qml").read_text(encoding="utf-8")
        self.assertIn("readonly property bool chip: root.raised && !panel\n", block)
        self.assertIn("    color: hair.chip ? Qt.alpha(fill, hair.hovered ? 0.3 : 0.16) : ", block)
        self.assertIn("readonly property bool capped: hair.chip || (index === 0 ? root.capLeft : root.capRight)\n", block)
        self.assertEqual(block.count("        font.bold: hair.chip\n"), 2)      # the label and the probe that measures it
        self.assertEqual(block.count("color: Qt.alpha(root.tone, hair.hovered || hair.chip ? 0.8 : 0.3)\n"), 2)


if __name__ == "__main__":
    unittest.main()
