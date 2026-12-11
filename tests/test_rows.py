"""Sidebar layout tests: the notation of modules.json and the row arithmetic in Frame/Rows.js, run with node.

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
ROWS = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Frame" / "Rows.js"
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


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def block(name, hidden=False, optional=False, arg="", hush=False):
    return {"name": name, "hidden": hidden, "optional": optional, "hush": hush, "arg": arg}


def cell(need, hidden=False, optional=False, present=True, fills=False):
    return {"need": need, "hidden": hidden, "optional": optional, "present": present, "fills": fills}


@unittest.skipUnless(NODE, "node is not installed")
class Rows(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(ROWS)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_a_block_keeps_its_marks(self):
        self.assertEqual(self.call("parse", "-cascade:procs?"), {"members": [block("cascade", True, True, "procs")]})
        self.assertEqual(self.call("parse", " net "), {"members": [block("net")]})

    def test_a_row_is_a_list_or_names_joined_by_plus(self):
        as_list, as_string = self.calls(["parse", ["meters:cpu", "meters:mem"]], ["parse", "meters:cpu+meters:mem"])
        self.assertEqual(as_list, {"members": [block("meters", arg="cpu"), block("meters", arg="mem")]})
        self.assertEqual(as_string, as_list)

    def test_each_member_keeps_its_own_marks(self):
        self.assertEqual(self.call("parse", ["-notify", "audio?", "readout:load"]),
                         {"members": [block("notify", hidden=True), block("audio", optional=True), block("readout", arg="load")]})

    def test_a_row_of_one_is_that_block(self):
        self.assertEqual(self.call("parse", ["net"]), self.call("parse", "net"))
        self.assertEqual(self.call("item", self.call("parse", ["net"])), "net")

    def test_every_form_round_trips(self):
        texts = ["net", "-disks", "spectrum?", "cascade:procs", "-readout:load?", "meters:cpu+-meters:mem?", "tray+actions+notify"]
        formatted = self.calls(*[["format", self.call("parse", text)] for text in texts])
        self.assertEqual(formatted, texts)
        items = [["meters:cpu", "-meters:mem?"], "net"]
        self.assertEqual(self.calls(*[["item", self.call("parse", it)] for it in items]), items)
        self.assertEqual(self.call("item", self.call("parse", "a+b")), ["a", "b"])

    def test_the_quiet_mark_stands_with_the_others_in_either_order(self):
        self.assertEqual(self.calls(["parse", "bluetooth~"], ["parse", "tray~?"], ["parse", "tray?~"], ["parse", "-readout:load~"]),
                         [{"members": [block("bluetooth", hush=True)]},
                          {"members": [block("tray", optional=True, hush=True)]},
                          {"members": [block("tray", optional=True, hush=True)]},
                          {"members": [block("readout", hidden=True, arg="load", hush=True)]}])
        self.assertEqual(self.call("parse", ["notify~", "audio?"]),
                         {"members": [block("notify", hush=True), block("audio", optional=True)]})

    def test_the_quiet_mark_round_trips_in_one_order(self):
        texts = ["bluetooth~", "tray~?", "-readout:load~?", "meters:cpu+notify~", "-agents~"]
        self.assertEqual(self.calls(*[["format", self.call("parse", text)] for text in texts]), texts)
        self.assertEqual(self.call("format", self.call("parse", "tray?~")), "tray~?")
        self.assertEqual(self.call("item", self.call("parse", ["timer~", "awake~?"])), ["timer~", "awake~?"])

    def test_each_mark_is_taken_once(self):
        self.assertEqual(self.call("parse", "tray~~"), {"members": [block("tray~", hush=True)]})
        self.assertEqual(self.call("parse", "tray??"), {"members": [block("tray?", optional=True)]})

    def test_toggle_and_order_keep_the_quiet_mark(self):
        result = self.call("toggle", [["timer~", "awake~?"], "bluetooth~"], "awake")
        self.assertEqual(result, {"list": [["timer~", "-awake~?"], "bluetooth~"], "error": ""})
        self.assertEqual(self.call("toggle", result["list"], "awake")["list"], [["timer~", "awake~?"], "bluetooth~"])
        self.assertEqual(self.call("order", "notify~,tray?~+timer~, readout:load~"),
                         {"list": ["notify~", ["tray~?", "timer~"], "readout:load~"], "error": ""})

    def test_quiet_after_is_seconds_with_a_default(self):
        self.assertEqual(self.calls(["quietAfter", None], ["quietAfter", 2], ["quietAfter", 0], ["quietAfter", 1.5],
                                    ["quietAfter", "3"], ["quietAfter", -1], ["quietAfter", "soon"], ["quietAfter", True]),
                         [5000, 2000, 0, 1500, 3000, 5000, 5000, 5000])

    def test_items_that_name_no_block_are_dropped(self):
        self.assertEqual(self.call("entries", ["a++b", "+", " ", [], "c"]),
                         [{"members": [block("a"), block("b")]}, {"members": [block("c")]}])

    def test_toggle_reaches_a_member_of_a_row(self):
        result = self.call("toggle", [["meters:cpu", "meters:mem"], "net"], "meters:mem")
        self.assertEqual(result, {"list": [["meters:cpu", "-meters:mem"], "net"], "error": ""})
        again = self.call("toggle", result["list"], "meters:mem")
        self.assertEqual(again["list"], [["meters:cpu", "meters:mem"], "net"])

    def test_toggle_without_an_argument_takes_the_first_in_reading_order(self):
        result = self.call("toggle", ["net", ["readout:load", "readout:uptime"], "readout:disk"], "readout")
        self.assertEqual(result["list"], ["net", ["-readout:load", "readout:uptime"], "readout:disk"])

    def test_toggle_refuses_a_missing_block_and_a_row(self):
        listed = ["net", ["tray", "actions"]]
        self.assertEqual(self.call("toggle", listed, "disks"), {"list": listed, "error": "missing"})
        self.assertEqual(self.call("toggle", listed, "tray+actions"), {"list": listed, "error": "row"})
        self.assertEqual(self.call("toggle", listed, "readout:load"), {"list": listed, "error": "missing"})

    def test_order_splits_on_commas_and_keeps_rows(self):
        self.assertEqual(self.call("order", " meters:cpu+meters:mem, net ,,-cascade:procs?"),
                         {"list": [["meters:cpu", "meters:mem"], "net", "-cascade:procs?"], "error": ""})
        self.assertEqual(self.call("order", " , + "), {"list": [], "error": "empty list"})

    def test_split_shares_whole_pixels_and_the_last_takes_the_rest(self):
        self.assertEqual(self.call("split", 192, 6, [True, True]), [{"x": 0, "width": 93}, {"x": 99, "width": 93}])
        self.assertEqual(self.call("split", 193, 6, [True, True]), [{"x": 0, "width": 93}, {"x": 99, "width": 94}])
        self.assertEqual(self.call("split", 192, 6, [True, True, True]),
                         [{"x": 0, "width": 60}, {"x": 66, "width": 60}, {"x": 132, "width": 60}])

    def test_split_leaves_a_lone_block_the_whole_width_shown_or_not(self):
        self.assertEqual(self.calls(["split", 192, 6, [True]], ["split", 192, 6, [False]], ["split", 7.5, 6, [False, True]]),
                         [[{"x": 0, "width": 192}], [{"x": 0, "width": 192}], [{"x": 0, "width": 7.5}, {"x": 0, "width": 7.5}]])

    def test_split_gives_a_member_not_shown_no_share(self):
        self.assertEqual(self.call("split", 224, 8, [True, False, True]),
                         [{"x": 0, "width": 108}, {"x": 0, "width": 224}, {"x": 116, "width": 108}])
        self.assertEqual(self.call("split", 224, 8, [False, False]), [{"x": 0, "width": 224}, {"x": 0, "width": 224}])

    def test_fit_of_plain_blocks(self):
        rows = [{"members": [cell(50)]}, {"members": [cell(40, optional=True)]}, {"members": [cell(0, fills=True)]}]
        verdict = self.call("fit", rows, 200, 6, 176, 110)
        self.assertEqual(verdict["shown"], [True, False, True])
        self.assertEqual(verdict["slotOf"], [[0], [-1], [1]])
        self.assertEqual((verdict["used"], verdict["reserve"]), (56, 176))
        roomy = self.call("fit", rows, 400, 6, 176, 110)
        self.assertEqual(roomy["shown"], [True, True, True])
        self.assertEqual(roomy["slotOf"], [[0], [1], [2]])

    def test_a_row_needs_its_tallest_and_counts_colours_on(self):
        rows = [{"members": [cell(50), cell(70)]}, {"members": [cell(30)]}]
        verdict = self.call("fit", rows, 400, 6, 176, 110)
        self.assertEqual(verdict["needs"], [70, 30])
        self.assertEqual(verdict["used"], 76 + 36)
        self.assertEqual(verdict["slotOf"], [[0, 1], [2]])

    def test_a_member_hidden_or_absent_takes_no_colour_and_no_height(self):
        rows = [{"members": [cell(90, hidden=True), cell(40)]}, {"members": [cell(90, present=False), cell(20)]}]
        verdict = self.call("fit", rows, 400, 6, 176, 110)
        self.assertEqual(verdict["needs"], [40, 20])
        self.assertEqual(verdict["slotOf"], [[-1, 0], [-1, 1]])

    def test_a_row_with_nothing_to_show_takes_no_space(self):
        rows = [{"members": [cell(50, hidden=True), cell(50, present=False)]}, {"members": [cell(30)]}]
        verdict = self.call("fit", rows, 400, 6, 176, 110)
        self.assertEqual(verdict["shown"], [False, True])
        self.assertEqual(verdict["slotOf"], [[-1, -1], [0]])
        self.assertEqual(verdict["used"], 36)

    def test_a_row_is_dropped_only_when_every_member_shown_is_optional(self):
        mixed = [{"members": [cell(50, optional=True), cell(50)]}]
        self.assertEqual(self.call("fit", mixed, 10, 6, 0, 0)["shown"], [True])
        optional = [{"members": [cell(50, optional=True), cell(50, optional=True)]}]
        self.assertEqual(self.call("fit", optional, 10, 6, 0, 0)["shown"], [False])
        beside_hidden = [{"members": [cell(50, optional=True), cell(50, hidden=True)]}]
        self.assertEqual(self.call("fit", beside_hidden, 10, 6, 0, 0)["shown"], [False])

    def test_span_is_the_row_that_holds_an_item(self):
        self.assertEqual(self.call("span", {"parent": {"parent": {"sidebarRow": True, "parent": None, "id": "row"}}}),
                         {"sidebarRow": True, "parent": None, "id": "row"})
        self.assertEqual(self.call("span", {"parent": None, "id": "bar"}), {"parent": None, "id": "bar"})


if __name__ == "__main__":
    unittest.main()
