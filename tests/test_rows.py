"""Layout tests: the notation of modules.json, the row arithmetic and the strip fit in Frame/Rows.js, and the
catalog of blocks in Frame/Blocks.js, run with node.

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
BLOCKS = ROWS.with_name("Blocks.js")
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

# Prints the names in Blocks.js's catalog.
CATALOG = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
process.stdout.write(JSON.stringify(new Function(source + "\nreturn Object.keys(catalog);")()));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def block(name, hidden=False, optional=False, arg="", hush=False):
    return {"name": name, "hidden": hidden, "optional": optional, "hush": hush, "arg": arg}


def cell(need, hidden=False, optional=False, present=True, fills=False):
    return {"need": need, "hidden": hidden, "optional": optional, "present": present, "fills": fills}


def piece(hidden=False, optional=False, present=True):
    return {"hidden": hidden, "optional": optional, "present": present}


def run(library, calls):
    """Answers `calls` with `library` loaded."""
    return subprocess.run([NODE, "-e", HARNESS, str(library)], input=json.dumps(calls),
                          capture_output=True, text=True, check=False)


@unittest.skipUnless(NODE, "node is not installed")
class Rows(unittest.TestCase):
    def calls(self, *calls):
        done = run(ROWS, calls)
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

    def test_only_a_strips_order_may_be_empty(self):
        self.assertEqual(self.calls(["order", "", "left-top"], ["order", " , ", "middle-bottom"], ["order", "", "left"],
                                    ["order", "", "top"]),
                         [{"list": [], "error": ""}, {"list": [], "error": ""}, {"list": [], "error": "empty list"},
                          {"list": [], "error": "empty list"}])

    def test_a_stretch_takes_in_the_boxes_that_stand_together(self):
        box = {"y": 100, "height": 50}
        at = lambda y, height=50: {"y": y, "height": height}
        self.assertEqual(self.calls(["stretch", box, [], 8],
                                    ["stretch", box, [at(158)], 8],
                                    ["stretch", box, [at(159)], 8],
                                    ["stretch", box, [at(42), at(-16)], 8],
                                    ["stretch", box, [at(274), at(158), at(216)], 8],
                                    ["stretch", box, [at(300), at(100)], 8]),
                         [box, at(100, 108), box, at(-16, 166), at(100, 224), box])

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

    def test_a_strip_is_named_for_its_screen_and_edge(self):
        self.assertEqual(self.calls(["stripSide", "left-top"], ["stripSide", "right-bottom"], ["stripSide", "away-top"],
                                    ["stripSide", "middle-bottom"], ["stripSide", "top"]),
                         ["left", "right", "away", "", ""])

    def test_a_strip_opens_rows_up_into_their_blocks(self):
        result = self.call("strip", [["meters:cpu", "meters:mem?"], "todo~", "-net"], [], [])
        self.assertEqual(result["entries"], [{"members": [block("meters", arg="cpu")]},
                                             {"members": [block("meters", optional=True, arg="mem")]},
                                             {"members": [block("todo", hush=True)]},
                                             {"members": [block("net", hidden=True)]}])
        self.assertEqual(result["out"], [])

    def test_a_block_the_sidebar_lists_stays_there(self):
        result = self.call("strip", ["meters:cpu", "todo", "readout:load", "net"],
                           [["meters:mem", "-todo"], "readout:load?", "net:x"], [])
        self.assertEqual(result["entries"], [{"members": [block("meters", arg="cpu")]}])
        self.assertEqual(result["out"], [{"name": "todo", "why": "sidebar"}, {"name": "readout:load", "why": "sidebar"},
                                         {"name": "net", "why": "sidebar"}])

    def test_a_block_without_an_argument_holds_those_with_one(self):
        result = self.call("strip", ["meters:cpu", "readout:temp", "windows"], ["meters", "readout:load", "windows:list"], [])
        self.assertEqual(result["entries"], [{"members": [block("readout", arg="temp")]}])
        self.assertEqual([out["name"] for out in result["out"]], ["meters:cpu", "windows"])
        self.assertEqual(self.calls(["same", block("meters"), block("meters", arg="cpu")],
                                    ["same", block("meters", arg="cpu"), block("meters", arg="mem")],
                                    ["same", block("todo", hidden=True), block("todo", optional=True)],
                                    ["same", block("net"), block("tray")]),
                         [True, False, True, False])

    def test_a_bare_meters_block_does_not_hold_the_meters_shown_only_when_named(self):
        result = self.call("strip", ["meters:gpu", "meters:load", "meters:mem"], ["meters"], [])
        self.assertEqual(result["entries"], [{"members": [block("meters", arg="gpu")]},
                                             {"members": [block("meters", arg="load")]}])
        self.assertEqual([out["name"] for out in result["out"]], ["meters:mem"])
        self.assertEqual(self.calls(["same", block("meters"), block("meters", arg="gpu")],
                                    ["same", block("meters", arg="load"), block("meters")],
                                    ["same", block("meters", arg="gpu"), block("meters", arg="gpu")],
                                    ["same", block("readout"), block("readout", arg="gpu")]),
                         [False, False, True, True])

    def test_a_block_not_made_for_a_strip_is_left_out(self):
        result = self.call("strip", ["spectrum?", "cascade:procs", "notify"], ["notify"], ["spectrum", "cascade"])
        self.assertEqual(result["entries"], [])
        self.assertEqual(result["out"], [{"name": "spectrum", "why": "refused"}, {"name": "cascade:procs", "why": "refused"},
                                         {"name": "notify", "why": "sidebar"}])

    def test_the_room_of_a_strip_keeps_320_px_for_the_title(self):
        self.assertEqual(self.calls(["stripRoom", 1000, 200], ["stripRoom", 500, 200], ["stripRoom", 320, 0]), [480, 0, 0])

    def test_a_level_fills_its_bar_from_0_to_1(self):
        self.assertEqual(self.calls(["stripLevel", 50], ["stripLevel", 140], ["stripLevel", -5], ["stripLevel", None],
                                    ["stripLevel", "50"]),
                         [0.5, 1, 0, 0, 0])

    def test_a_strip_with_room_shows_every_block(self):
        verdict = self.call("stripFit", [piece(), piece(optional=True), piece()], 1000, 200)
        self.assertEqual(verdict, {"shown": [True, True, True], "slotOf": [0, 1, 2], "used": 600})

    def test_a_full_strip_drops_optional_blocks_first_the_last_first(self):
        blocks = [piece(optional=True), piece(), piece(optional=True), piece()]
        self.assertEqual(self.call("stripFit", blocks, 799, 200)["shown"], [True, True, False, True])
        self.assertEqual(self.call("stripFit", blocks, 599, 200)["shown"], [False, True, False, True])

    def test_then_the_last_in_the_list(self):
        blocks = [piece(optional=True), piece(), piece(), piece()]
        verdict = self.call("stripFit", blocks, 450, 200)
        self.assertEqual(verdict, {"shown": [False, True, True, False], "slotOf": [-1, 0, 1, -1], "used": 400})
        self.assertEqual(self.call("stripFit", blocks, 0, 200)["shown"], [False, False, False, False])

    def test_blocks_that_take_no_room_all_show(self):
        self.assertEqual(self.call("stripFit", [piece(), piece(optional=True)], 100, 0),
                         {"shown": [True, True], "slotOf": [0, 1], "used": 0})

    def test_a_block_hidden_or_absent_takes_no_room(self):
        blocks = [piece(hidden=True), piece(present=False), piece(), piece(optional=True)]
        verdict = self.call("stripFit", blocks, 400, 200)
        self.assertEqual(verdict, {"shown": [False, False, True, True], "slotOf": [-1, -1, 0, 1], "used": 400})

    def test_the_one_line_is_the_line_else_label_and_value_else_label_else_name(self):
        self.assertEqual(self.calls(["stripLine", {"line": "CPU 12%", "label": "CPU", "value": "12%", "name": "meters:cpu"}],
                                    ["stripLine", {"label": "Tasks", "value": 3, "name": "todo"}],
                                    ["stripLine", {"line": " ", "label": "Updates", "value": ""}],
                                    ["stripLine", {"label": "Tray"}],
                                    ["stripLine", {"value": "--"}],
                                    ["stripLine", {"name": "readout:load"}],
                                    ["stripLine", {}]),
                         ["CPU 12%", "Tasks 3", "Updates", "Tray", "--", "readout:load", ""])
        self.assertEqual(self.calls(["stripLine", {"line": "LOAD 0.4", "label": "Load", "value": "0.4 0.3"}],
                                    ["stripLine", {"line": None, "label": "Tray", "value": None, "name": "tray"}],
                                    ["stripLine", {"line": None, "label": None, "value": None, "name": "todo"}]),
                         ["LOAD 0.4", "Tray", "todo"])

    def test_a_delay_is_seconds_with_a_default(self):
        self.assertEqual(self.calls(["delayMs", None, 0.15], ["delayMs", 0.3, 0.15], ["delayMs", "0.5", 0.15],
                                    ["delayMs", 0, 0.3], ["delayMs", -1, 0.3], ["delayMs", "soon", 0.3]),
                         [150, 300, 500, 0, 300, 300])

    def test_a_strip_block_stands_in_its_whole_form(self):
        pop = {"stripEdge": "top", "parent": {"parent": None, "id": "frame"}, "id": "pop"}
        inside = {"parent": {"parent": pop, "id": "block"}, "id": "cell"}
        self.assertEqual(self.calls(["stripPop", inside], ["stripPop", pop], ["stripPop", {"stripEdge": "", "parent": None}]),
                         [pop, pop, None])
        self.assertEqual(self.call("span", inside), pop)

    def test_a_card_opens_below_a_top_strip_block_and_above_a_bottom_one(self):
        top = {"parent": {"stripEdge": "top", "parent": None}}
        bottom = {"parent": {"stripEdge": "bottom", "parent": None}}
        self.assertEqual(self.calls(["stripPlacement", top, "beside"], ["stripPlacement", bottom, "left"],
                                    ["stripPlacement", {"parent": None}, "left"], ["stripPlacement", None, "above"]),
                         ["below", "above", "left", "above"])

    def test_a_strip_says_where_each_block_it_keeps_stands(self):
        result = self.call("strip", ["notify", ["meters:cpu", "todo", "meters:mem"], "spectrum"], ["todo"], ["spectrum"])
        self.assertEqual(result["at"], [{"entry": 0, "member": 0}, {"entry": 1, "member": 0}, {"entry": 1, "member": 2}])

    def test_locate_finds_a_block_as_toggle_does(self):
        layout = ["notify", ["meters:cpu", "-meters:mem~"], "", "readout:load?"]
        self.assertEqual(self.calls(["locate", layout, "meters"], ["locate", layout, "meters:mem"],
                                    ["locate", layout, "readout"], ["locate", layout, "net"], ["locate", layout, "a+b"]),
                         [{"entry": 1, "member": 0}, {"entry": 1, "member": 1}, {"entry": 2, "member": 0}, None, None])

    def test_a_move_keeps_marks_and_arguments(self):
        lists = {"left": ["notify", "updates~?", "-net"], "left-top": ["meters:cpu"]}
        self.assertEqual(self.call("move", lists, "left", {"entry": 1, "member": 0}, "left-top", 0),
                         {"lists": {"left": ["notify", "-net"], "left-top": ["updates~?", "meters:cpu"]}, "error": ""})
        self.assertEqual(self.call("move", lists, "left", {"entry": 2, "member": 0}, "left-top", None)["lists"],
                         {"left": ["notify", "updates~?"], "left-top": ["meters:cpu", "-net"]})

    def test_a_block_pulled_from_a_row_leaves_the_others_a_row(self):
        lists = {"right": ["notify", ["meters:cpu", "meters:mem", "audio"]], "right-bottom": []}
        self.assertEqual(self.call("move", lists, "right", {"entry": 1, "member": 1}, "right-bottom", 5)["lists"],
                         {"right": ["notify", ["meters:cpu", "audio"]], "right-bottom": ["meters:mem"]})
        self.assertEqual(self.call("move", {"right": [["notify", "audio"]], "away": []}, "right", {"entry": 0, "member": 0},
                                   "away", 0)["lists"],
                         {"right": ["audio"], "away": ["notify"]})

    def test_a_drop_goes_between_rows_never_into_one(self):
        lists = {"left": ["todo"], "left-top": ["notify", "a+b", "net"]}
        self.assertEqual(self.call("move", lists, "left", {"entry": 0, "member": 0}, "left-top", 2)["lists"]["left-top"],
                         ["notify", ["a", "b"], "todo", "net"])

    def test_a_move_along_one_list_counts_places_as_it_stood(self):
        lists = {"left-top": ["a", "b", "c", "d"]}
        moved = [self.call("move", lists, "left-top", {"entry": 1, "member": 0}, "left-top", place)["lists"]
                 for place in (0, 1, 2, 3, 4, None)]
        self.assertEqual(moved, [{"left-top": ["b", "a", "c", "d"]}, {"left-top": ["a", "b", "c", "d"]},
                                 {"left-top": ["a", "b", "c", "d"]}, {"left-top": ["a", "c", "b", "d"]},
                                 {"left-top": ["a", "c", "d", "b"]}, {"left-top": ["a", "c", "d", "b"]}])
        self.assertEqual(self.call("move", {"left": [["a", "b"], "c"]}, "left", {"entry": 0, "member": 0}, "left", 0)["lists"],
                         {"left": ["a", "b", "c"]})

    def test_the_first_and_last_place_and_past_the_end(self):
        lists = {"left": ["x"], "left-top": ["a", "b"]}
        at = {"entry": 0, "member": 0}
        self.assertEqual([self.call("move", lists, "left", at, "left-top", place)["lists"]["left-top"] for place in (0, 2, 9, -1, "1")],
                         [["x", "a", "b"], ["a", "b", "x"], ["a", "b", "x"], ["a", "b", "x"], ["a", "b", "x"]])

    def test_a_move_of_no_block_is_refused(self):
        lists = {"left": ["x", "a+b"], "left-top": []}
        self.assertEqual(self.calls(["move", lists, "left", {"entry": 4, "member": 0}, "left-top", 0],
                                    ["move", lists, "left", {"entry": 1, "member": 2}, "left-top", 0],
                                    ["move", lists, "left", None, "left-top", 0],
                                    ["move", lists, "right", {"entry": 0, "member": 0}, "left-top", 0]),
                         [{"lists": {}, "error": "missing"}] * 4)

    def test_a_move_to_a_list_the_file_lacks_starts_it(self):
        self.assertEqual(self.call("move", {"left": ["a"]}, "left", {"entry": 0, "member": 0}, "away-bottom", 0)["lists"],
                         {"left": [], "away-bottom": ["a"]})

    def test_a_write_keeps_the_other_keys_of_the_file(self):
        held = {"left": ["a", "b"], "left-top": ["c"], "note": "mine", "right": ["d"]}
        self.assertEqual(self.call("merge", held, {"left": ["b"], "left-top": ["c", "a"]}),
                         {"left": ["b"], "left-top": ["c", "a"], "note": "mine", "right": ["d"]})
        self.assertEqual(self.call("merge", held, {"left": ["a", "b", "c"], "left-top": []}),
                         {"left": ["a", "b", "c"], "note": "mine", "right": ["d"]})
        self.assertEqual(held["left-top"], ["c"])

    def test_a_write_leaves_out_only_the_strips_that_are_empty(self):
        held = {"left": ["a"], "away-bottom": [], "middle-top": "odd", "top": []}
        self.assertEqual(self.call("merge", held, {"left": [], "right-top": []}),
                         {"left": [], "middle-top": "odd", "top": []})

    def test_get_prints_every_list_but_the_empty_strips(self):
        self.assertEqual(self.call("printed", {"left": [], "right": ["a", ["b", "c"]], "left-top": [], "right-bottom": ["d~"],
                                               "away-top": [" + ", ""]}),
                         {"left": [], "right": ["a", "b+c"], "right-bottom": ["d~"]})

    def test_a_strip_refuses_a_block_its_sidebar_would_still_list(self):
        lists = {"left": ["tray", "net"], "right": ["tray", "todo"], "left-top": []}
        self.assertEqual(self.call("move", lists, "right", {"entry": 0, "member": 0}, "left-top", 0),
                         {"lists": {}, "error": "sidebar"})
        self.assertEqual(self.call("move", {"left": ["meters"], "right": ["meters:cpu"]}, "right", {"entry": 0, "member": 0},
                                   "left-bottom", 0)["error"], "sidebar")
        self.assertEqual(self.call("move", lists, "left", {"entry": 0, "member": 0}, "left-top", 0)["lists"],
                         {"left": ["net"], "left-top": ["tray"]})
        self.assertEqual(self.call("move", lists, "right", {"entry": 1, "member": 0}, "middle-top", 0)["error"], "")

    def test_a_block_put_on_a_strip_leaves_the_strips_of_its_screen(self):
        lists = {"left": ["meters", "net", "todo"], "left-top": ["meters:cpu", "todo", "net"], "left-bottom": ["notify", "todo"],
                 "right": ["net"], "right-top": ["net"]}
        self.assertEqual(self.call("move", lists, "left", {"entry": 1, "member": 0}, "left-top", 3)["lists"],
                         {"left": ["meters", "todo"], "left-top": ["meters:cpu", "todo", "net"]})
        self.assertEqual(self.call("move", lists, "left", {"entry": 2, "member": 0}, "left-bottom", 0)["lists"],
                         {"left": ["meters", "net"], "left-top": ["meters:cpu", "net"], "left-bottom": ["todo", "notify"]})
        self.assertEqual(self.call("move", lists, "right-top", {"entry": 0, "member": 0}, "left-top", 0)["error"], "sidebar")
        self.assertEqual(self.call("move", {"left-top": ["net", ["todo", "net:x"]], "left-bottom": ["net"]}, "left-bottom",
                                   {"entry": 0, "member": 0}, "left-top", 0)["lists"],
                         {"left-top": ["net", "todo"], "left-bottom": []})

    def test_a_block_pulled_out_of_a_sidebar_leaves_the_strips_it_was_kept_from(self):
        lists = {"left": ["meters", "todo"], "left-top": ["meters:cpu", "todo"], "left-bottom": ["todo~"], "right": ["net"],
                 "right-bottom": ["todo", "net:x"]}
        self.assertEqual(self.call("move", lists, "left", {"entry": 1, "member": 0}, "right", 1)["lists"],
                         {"left": ["meters"], "right": ["net", "todo"], "left-top": ["meters:cpu"], "left-bottom": [],
                          "right-bottom": ["net:x"]})
        self.assertEqual(self.call("move", lists, "left", {"entry": 0, "member": 0}, "left", 2)["lists"],
                         {"left": ["todo", "meters"], "left-top": ["todo"]})

    def test_a_strip_is_full_when_one_more_block_does_not_fit(self):
        self.assertEqual(self.calls(["stripFull", 0, 199, 200], ["stripFull", 0, 200, 200], ["stripFull", 2, 600, 200],
                                    ["stripFull", 3, 600, 200], ["stripFull", 5, 100, 0]),
                         [True, False, False, True, False])

    def test_a_place_is_before_the_first_block_whose_middle_lies_past_the_pointer(self):
        shown = [{"entry": 0, "from": 0, "to": 100}, {"entry": 2, "from": 100, "to": 200}, {"entry": 3, "from": 200, "to": 300}]
        self.assertEqual([self.call("placeAt", shown, at, 5) for at in (-10, 49, 51, 160, 260, 400)], [0, 0, 2, 3, 5, 5])
        self.assertEqual(self.call("placeAt", [], 10, 2), 2)

    def test_a_row_is_one_unit_for_a_place(self):
        shown = [{"entry": 0, "from": 0, "to": 100}, {"entry": 1, "from": 100, "to": 200}, {"entry": 1, "from": 200, "to": 300},
                 {"entry": 2, "from": 300, "to": 400}]
        self.assertEqual([self.call("placeAt", shown, at, 3) for at in (120, 190, 210, 260, 360)], [1, 1, 2, 2, 3])

    def test_a_rows_key_is_its_blocks_names_and_arguments(self):
        self.assertEqual(self.call("rowKeys", [[block("net")], [block("meters", arg="cpu"), block("todo")], [block("readout", arg="a:b")]]),
                         ["net", "meters:cpu+todo", "readout:a:b"])

    def test_a_rows_key_ignores_its_marks(self):
        self.assertEqual(self.call("rowKeys", [[block("net", hidden=True, optional=True, hush=True)], [block("todo"), block("net", hush=True)]]),
                         self.call("rowKeys", [[block("net")], [block("todo"), block("net")]]))

    def test_a_repeated_row_is_counted(self):
        self.assertEqual(self.call("rowKeys", [[block("net")], [block("meters", arg="cpu")], [block("net", hidden=True)], [block("net")],
                                               [block("meters", arg="cpu")], [block("meters")]]),
                         ["net", "meters:cpu", "net#2", "net#3", "meters:cpu#2", "meters"])

    def test_a_rows_key_stays_while_others_come_and_go(self):
        before = self.call("rowKeys", [[block("net")], [block("todo")], [block("weather")]])
        after = self.call("rowKeys", [[block("weather")], [block("audio")], [block("todo", hush=True)]])
        self.assertEqual([before[2], before[1]], [after[0], after[2]])
        self.assertEqual(self.call("rowKeys", []), [])

    def test_a_blocks_key_stays_whatever_row_holds_it(self):
        alone = self.call("blockKeys", [[block("weather")], [block("net")], [block("cascade", arg="procs")]])
        joined = self.call("blockKeys", [[block("weather"), block("net", hidden=True)], [block("cascade", arg="procs")]])
        self.assertEqual(alone, [["weather"], ["net"], ["cascade:procs"]])
        self.assertEqual(joined, [["weather", "net"], ["cascade:procs"]])

    def test_a_repeated_block_is_counted_across_rows(self):
        self.assertEqual(self.call("blockKeys", [[block("net"), block("todo")], [block("net")], [block("todo"), block("net")]]),
                         [["net", "todo"], ["net#2"], ["todo#2", "net#3"]])
        self.assertEqual(self.call("blockKeys", []), [])

    def test_the_gap_opens_before_the_first_block_at_or_past_the_place(self):
        self.assertEqual(self.calls(["gapAt", [0, 2, 3], 0], ["gapAt", [0, 2, 3], 1], ["gapAt", [0, 2, 3], 3],
                                    ["gapAt", [0, 2, 3], 4], ["gapAt", [], 0], ["gapAt", [0], None]),
                         [0, 1, 2, 3, 0, -1])


class TheQmlUsesTheRules(unittest.TestCase):
    """The rules of the strips that the node tests above run are the ones the QML calls."""

    def source(self, theme, *parts):
        """A file of the frame's config in `theme`, as text."""
        return ROWS.parents[4].joinpath(theme, "quickshell", "lcars", *parts).read_text(encoding="utf-8")

    def test_the_strip_takes_its_room_from_the_rule(self):
        self.assertIn("Rows.stripRoom(row.width, taken)", self.source("lcars", "Frame", "StripStack.qml"))

    def test_the_sidebar_keys_its_blocks_apart_from_its_rows(self):
        self.assertIn("Rows.blockKeys(", self.source("lcars", "Frame", "SideStack.qml"))

    def test_both_hosts_key_their_rows_by_the_rule(self):
        for host in ("SideStack.qml", "StripStack.qml"):
            source = self.source("lcars", "Frame", host)
            self.assertIn("Rows.rowKeys(", source)
            self.assertIn("ScriptModel", source)

    def test_both_level_bars_take_their_fill_from_the_rule(self):
        for theme in ("lcars", "hairline"):
            self.assertIn("fraction: Rows.stripLevel(level)", self.source(theme, "Frame", "LevelBar.qml"))

    def test_the_layouts_are_saved_and_printed_by_the_rules(self):
        slots = self.source("lcars", "Slots.qml")
        for call in ("Rows.merge(held, changes)", "Rows.printed(lists())", "Rows.order(text, layout)", "Rows.move(all, from, at, to, place)"):
            self.assertIn(call, slots)


@unittest.skipUnless(NODE, "node is not installed")
class Blocks(unittest.TestCase):
    def calls(self, *calls):
        done = run(BLOCKS, calls)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_the_catalog_names_each_block_by_its_file(self):
        self.assertEqual(self.calls(["describe", "timer"], ["describe", "meters"], ["describe", "cascade"]),
                         [{"source": "../Modules/Countdown.qml", "color": "calm", "argProperty": "which"},
                          {"source": "../Modules/Meters.qml", "argProperty": "only"},
                          {"source": "../Modules/Cascade.qml", "fills": True, "argProperty": "mode", "strip": False}])

    def test_each_file_of_the_catalog_is_there(self):
        done = subprocess.run([NODE, "-e", CATALOG, str(BLOCKS)], capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        names = json.loads(done.stdout)
        self.assertIn("todo", names)
        frame = BLOCKS.parent
        for name, meta in zip(names, self.calls(*[["describe", name] for name in names])):
            self.assertTrue((frame / meta["source"]).resolve().is_file(), name)

    def test_any_other_name_is_a_block_of_ones_own(self):
        self.assertEqual(self.calls(["describe", "uptime"], ["describe", "disk-io"], ["describe", "a1-b2"]),
                         [{"source": "../Modules/Uptime.qml", "own": True},
                          {"source": "../Modules/DiskIo.qml", "own": True},
                          {"source": "../Modules/A1B2.qml", "own": True}])

    def test_a_name_that_could_not_be_a_file_is_none(self):
        self.assertEqual(self.calls(["describe", "Uptime"], ["describe", "disk--io"], ["describe", "-x"],
                                    ["describe", "1up"], ["describe", "a/b"], ["describe", ""]),
                         [None] * 6)

    def test_object_names_are_not_in_the_catalog(self):
        self.assertEqual(self.call_one("describe", "constructor"), {"source": "../Modules/Constructor.qml", "own": True})

    def test_spectrum_and_cascade_are_not_for_strips(self):
        self.assertEqual(sorted(self.call_one("stripless")), ["cascade", "spectrum"])

    def call_one(self, name, *args):
        return self.calls([name, *args])[0]


if __name__ == "__main__":
    unittest.main()
