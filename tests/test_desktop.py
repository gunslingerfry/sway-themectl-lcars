"""Where a moved card may lie on a desktop of several screens: Popups/Desktop.js, run with node.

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
DESKTOP = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Popups" / "Desktop.js"
NODE = shutil.which("node")

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results.
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args))));
"""

# A card 420 by 300 with its pin's tab standing 23 px above its top edge, as the base theme draws it.
CARD = {"x": 0, "y": -23, "width": 420, "height": 323}
NONE = {"left": 0, "right": 0, "top": 0, "bottom": 0}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def screen(name, x, y, width=1920, height=1080, clear=NONE):
    return {"name": name, "x": x, "y": y, "width": width, "height": height, "clear": clear}


def at(x, y):
    return {"x": x, "y": y}


TWO = [screen("A", 0, 0), screen("B", 1920, 0)]
THREE = [screen("A", 0, 0), screen("B", 1920, 0), screen("C", 3840, 0)]
# Hairline's rule: a sidebar's width and a grout at the desktop's outer edges, a grout elsewhere, and
# a bar's height with two grout at the top and the bottom of every screen.
HAIRLINE = [screen("A", 0, 0, clear={"left": 230, "right": 6, "top": 58, "bottom": 58}),
            screen("B", 1920, 0, clear={"left": 6, "right": 230, "top": 58, "bottom": 58})]


@unittest.skipUnless(NODE, "node is not installed")
class Desktop(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(DESKTOP)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_union_holds_the_card_and_its_tab(self):
        self.assertEqual(self.call("union", {"x": -32, "y": 0, "width": 452, "height": 300}, {"x": 376, "y": -23, "width": 34, "height": 24}),
                         {"x": -32, "y": -23, "width": 452, "height": 323})

    def test_a_desktop_point_on_each_screen(self):
        self.assertEqual(self.calls(["local", 2000, 50, TWO[1]], ["local", 2000, 50, screen("D", 1920, 300)]),
                         [at(80, 50), at(80, -250)])

    def test_two_side_by_side_a_card_may_lie_across_the_seam(self):
        self.assertEqual(self.call("keep", 1700, 100, CARD, TWO), at(1700, 100))
        self.assertEqual(self.call("showing", 1700, 100, CARD, TWO), ["A", "B"])

    def test_two_side_by_side_a_card_moved_across_is_on_the_other_alone(self):
        self.assertEqual(self.call("showing", 1920, 100, CARD, TWO), ["B"])
        self.assertEqual(self.call("showing", 1500, 100, CARD, TWO), ["A"])
        self.assertEqual(self.calls(["overlaps", 1500, 100, CARD, TWO[1]], ["overlaps", 1501, 100, CARD, TWO[1]]), [False, True])

    def test_the_outer_edges_hold_a_card(self):
        self.assertEqual(self.calls(["keep", 3700, 100, CARD, TWO], ["keep", -50, 10, CARD, TWO], ["keep", 1700, 900, CARD, TWO]),
                         [at(3420, 100), at(0, 23), at(1700, 780)])

    def test_three_side_by_side(self):
        self.assertEqual(self.call("keep", 3700, 100, CARD, THREE), at(3700, 100))
        self.assertEqual(self.calls(["showing", 2000, 100, CARD, THREE], ["showing", 3700, 100, CARD, THREE]), [["B"], ["B", "C"]])
        self.assertEqual(self.call("keep", 6000, -40, CARD, THREE), at(5340, 23))
        self.assertEqual(len(self.call("zones", CARD, THREE)), 6)

    def test_screens_of_different_heights(self):
        tall = [screen("A", 0, 0), screen("B", 1920, 0, 2560, 1440)]
        # Across the seam the shorter screen's bottom holds the card; wholly on the taller one it may go lower.
        self.assertEqual(self.call("keep", 1700, 900, CARD, tall), at(1700, 780))
        self.assertEqual(self.call("keep", 1850, 1000, CARD, tall), at(1920, 1000))
        self.assertEqual(self.call("keep", 4400, 2000, CARD, tall), at(4060, 1140))

    def test_a_screen_offset_in_y_leaves_corners_no_card_may_reach(self):
        offset = [screen("A", 0, 0), screen("B", 1920, 300)]
        self.assertEqual(self.call("keep", 1700, 400, CARD, offset), at(1700, 400))
        self.assertEqual(self.call("showing", 1700, 400, CARD, offset), ["A", "B"])
        # Above B's top edge the card cannot cross; the nearest room is wholly on A.
        self.assertEqual(self.call("keep", 1700, 100, CARD, offset), at(1500, 100))
        self.assertEqual(self.call("keep", 1800, 290, CARD, offset), at(1800, 323))

    def test_hairline_keeps_clear_of_sidebars_and_bars_but_crosses_the_seam(self):
        self.assertEqual(self.calls(["keep", 1700, 100, CARD, HAIRLINE], ["keep", 100, 30, CARD, HAIRLINE], ["keep", 3500, 900, CARD, HAIRLINE]),
                         [at(1700, 100), at(230, 81), at(3190, 722)])
        # Wholly on B, near the seam: the grout there does not hold a card that can cross.
        self.assertEqual(self.call("keep", 1922, 100, CARD, HAIRLINE), at(1922, 100))

    def test_stacked_screens_are_crossed_only_without_bars_to_keep_clear_of(self):
        stacked = [screen("A", 0, 0), screen("B", 0, 1080)]
        self.assertEqual(self.call("keep", 100, 900, CARD, stacked), at(100, 900))
        self.assertEqual(self.call("showing", 100, 900, CARD, stacked), ["A", "B"])
        bars = {"left": 0, "right": 0, "top": 58, "bottom": 58}
        barred = [screen("A", 0, 0, clear=bars), screen("B", 0, 1080, clear=bars)]
        self.assertEqual(self.call("keep", 100, 900, CARD, barred), at(100, 722))

    def test_a_card_too_big_for_any_room_is_held_by_the_near_edges(self):
        wide = {"x": 0, "y": -23, "width": 2000, "height": 323}
        self.assertEqual(self.call("keep", 500, 100, wide, [screen("A", 0, 0)]), at(0, 100))


if __name__ == "__main__":
    unittest.main()
