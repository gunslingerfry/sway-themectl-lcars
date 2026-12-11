"""Windows block tests: which windows Modules/Windows.js shows, their order and groups, the icon each gets, where a click goes, what its card lists, and its words, run with node.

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
WINDOWS = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "Windows.js"
NODE = shutil.which("node")

# Loads the library as QML would, without its pragma, each `.import "File.js" as Name` loaded the
# same way, and answers a list of [function, args...] calls read from stdin with the list of their
# results. JSON has no NaN or Infinity: the strings "NaN" and "Infinity" stand for them in the arguments.
HARNESS = r"""
const fs = require("fs");
const path = require("path");
function load(file) {
    const text = fs.readFileSync(file, "utf8");
    const imports = [...text.matchAll(/^\.import "([^"]+\.js)" as (\w+)/gm)];
    const source = text.replace(/^\.(pragma|import)\b.*$/gm, "");
    const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
    const libs = imports.map(([, name]) => load(path.join(path.dirname(file), name)));
    const listing = /^const GLYPHS\b/m.test(source) ? ", table: () => Object.keys(GLYPHS).map(id => [id, glyph(GLYPHS[id])])" : "";
    return new Function(...imports.map(([, , alias]) => alias), source + "\nreturn {" + names.join(",") + listing + "};")(...libs);
}
const lib = load(process.argv[1]);
const special = { "NaN": NaN, "Infinity": Infinity };
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args.map(a => a in special ? special[a] : a)))));
"""

TERM = "org.wezfurlong.wezterm"
SHELL = ""            # nf-dev-terminal
BROWSER = ""          # nf-fa-firefox
SLACK = "\U000f04b1"        # nf-md-slack, above U+FFFF
# Four windows over two screens, as the compositor announced them; the third has no app id.
DESK = [
    {"appId": TERM, "screens": ["DP-1"]},
    {"appId": "firefox", "screens": ["DP-2"]},
    {"appId": "", "screens": ["DP-1"]},
    {"appId": TERM, "screens": ["DP-2", "DP-1"]},
    {"appId": "", "screens": ["DP-2"]},
]


def view(con_id, app_id, title, focused=False, cls=None, floating=False):
    """A window's container in sway's tree; an X11 one has a class and no app id."""
    node = {"id": con_id, "type": "floating_con" if floating else "con", "name": title, "focused": focused,
            "app_id": None if cls else app_id, "nodes": [], "floating_nodes": []}
    if cls:
        node["window_properties"] = {"class": cls}
    return node


def workspace(num, name, nodes, floating=()):
    return {"id": 900 + num, "type": "workspace", "num": num, "name": name, "nodes": list(nodes),
            "floating_nodes": list(floating)}


def split(*nodes):
    return {"id": 800 + len(nodes), "type": "con", "name": None, "nodes": list(nodes), "floating_nodes": []}


# sway's tree, its outputs and workspaces in sway's order, not by number: workspace 3 is on DP-1
# before workspace 1, a workspace named "mail" has no number, and the scratchpad holds a window.
TREE = {"id": 1, "type": "root", "nodes": [
    {"id": 2, "type": "output", "name": "__i3", "nodes": [
        workspace(-1, "__i3_scratch", [], [view(40, "pavucontrol", "Volume", floating=True)])]},
    {"id": 3, "type": "output", "name": "DP-1", "nodes": [
        workspace(3, "3", [view(30, "firefox", "News")]),
        workspace(1, "1: " + SHELL + " ", [split(view(10, TERM, "one", focused=True), view(11, "", "two", cls="XTerm"))],
                  [view(12, TERM, "float", floating=True)]),
    ]},
    {"id": 4, "type": "output", "name": "DP-2", "nodes": [
        workspace(-1, "mail", [view(50, "org.gnome.Geary", "Inbox")]),
        workspace(2, "2: " + BROWSER + " ", [view(20, "firefox", "Docs"), view(21, TERM, "logs")]),
    ]},
]}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipUnless(NODE, "node is not installed")
class Windows(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(WINDOWS)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_scope_is_all_unless_it_says_screen(self):
        self.assertEqual(self.calls(["scope", "screen"], ["scope", "all"], ["scope", None], ["scope", "SCREEN"], ["scope", 1]),
                         ["screen", "all", "all", "all", "all"])

    def test_every_window_keeps_its_order(self):
        icons = self.call("arrange", DESK, "all", "DP-1", False)
        self.assertEqual([icon["members"] for icon in icons], [[0], [1], [2], [3], [4]])
        self.assertEqual([icon["appId"] for icon in icons], [TERM, "firefox", "", TERM, ""])

    def test_screen_scope_keeps_the_windows_on_that_screen(self):
        icons = self.call("arrange", DESK, "screen", "DP-1", False)
        self.assertEqual([icon["members"] for icon in icons], [[0], [2], [3]])
        self.assertEqual(self.call("arrange", DESK, "screen", "HDMI-A-1", False), [])

    def test_groups_share_the_first_windows_place(self):
        icons = self.call("arrange", DESK, "all", "", True)
        self.assertEqual([(icon["appId"], icon["members"]) for icon in icons],
                         [(TERM, [0, 3]), ("firefox", [1]), ("", [2]), ("", [4])])

    def test_groups_within_a_screen(self):
        icons = self.call("arrange", DESK, "screen", "DP-2", True)
        self.assertEqual([icon["members"] for icon in icons], [[1], [3], [4]])

    def test_arrange_takes_strays(self):
        self.assertEqual(self.calls(["arrange", None, "all", "", False], ["arrange", [None, {"screens": "DP-1"}], "screen", "DP-1", True]),
                         [[], []])
        self.assertEqual(self.call("arrange", [None, {}], "all", "", True),
                         [{"key": "w#0", "appId": "", "workspace": "", "members": [0], "gapAfter": False},
                          {"key": "w#1", "appId": "", "workspace": "", "members": [1], "gapAfter": False}])

    def test_tree_gives_every_window_with_its_workspace(self):
        windows = self.call("fromTree", TREE)
        self.assertEqual([(w["id"], w["appId"], w["title"], w["workspace"], w["number"], w["screens"]) for w in windows], [
            (10, TERM, "one", "1: " + SHELL + " ", 1, ["DP-1"]),
            (11, "XTerm", "two", "1: " + SHELL + " ", 1, ["DP-1"]),
            (12, TERM, "float", "1: " + SHELL + " ", 1, ["DP-1"]),
            (20, "firefox", "Docs", "2: " + BROWSER + " ", 2, ["DP-2"]),
            (21, TERM, "logs", "2: " + BROWSER + " ", 2, ["DP-2"]),
            (30, "firefox", "News", "3", 3, ["DP-1"]),
            (50, "org.gnome.Geary", "Inbox", "mail", -1, ["DP-2"]),
            (40, "pavucontrol", "Volume", "__i3_scratch", -1, []),
        ])
        self.assertEqual([w["id"] for w in windows if w["focused"]], [10])

    def test_tree_takes_strays(self):
        self.assertEqual(self.calls(["fromTree", None], ["fromTree", {}], ["fromTree", {"nodes": [None, 3, {"type": "con"}]}]),
                         [[], [], []])

    def test_order_is_by_number_then_named_then_scratchpad(self):
        windows = [{"workspace": "__i3_scratch", "number": -1, "id": 1}, {"workspace": "b", "number": -1, "id": 2},
                   {"workspace": "9", "number": 9, "id": 3}, {"workspace": "a", "number": -1, "id": 4},
                   {"workspace": "0", "number": 0, "id": 5}, {"workspace": "9", "number": 9, "id": 6}, None]
        self.assertEqual([w["id"] for w in self.call("ordered", windows)], [5, 3, 6, 2, 4, 1])

    def test_workspaces_stand_together_with_a_gap_between(self):
        windows = self.call("fromTree", TREE)
        icons = self.call("arrange", windows, "all", "", False)
        self.assertEqual([icon["members"] for icon in icons if icon["gapAfter"]], [[2], [4], [5], [6]])
        self.assertFalse(icons[-1]["gapAfter"])

    def test_groups_within_a_workspace(self):
        windows = self.call("fromTree", TREE)
        icons = self.call("arrange", windows, "all", "", True)
        self.assertEqual([(icon["appId"], icon["members"]) for icon in icons],
                         [(TERM, [0, 2]), ("XTerm", [1]), ("firefox", [3]), (TERM, [4]), ("firefox", [5]),
                          ("org.gnome.Geary", [6]), ("pavucontrol", [7])])

    def test_screen_scope_on_sway_keeps_the_workspaces_of_that_screen(self):
        windows = self.call("fromTree", TREE)
        self.assertEqual([icon["members"] for icon in self.call("arrange", windows, "screen", "DP-1", False)],
                         [[0], [1], [2], [5]])
        self.assertEqual([icon["members"] for icon in self.call("arrange", windows, "screen", "DP-2", False)],
                         [[3], [4], [6]])

    def test_a_label_of_one_or_two_characters_is_an_icon(self):
        self.assertEqual(self.calls(["workspaceIcon", "1: " + SHELL + " "], ["workspaceIcon", "0: " + SLACK + " "],
                                    ["workspaceIcon", "5:" + SLACK + SHELL], ["workspaceIcon", BROWSER],
                                    ["workspaceIcon", "7: ab"]),
                         [SHELL, SLACK, SLACK + SHELL, BROWSER, "ab"])

    def test_a_longer_label_or_none_is_no_icon(self):
        self.assertEqual(self.calls(["workspaceIcon", "4: mail"], ["workspaceIcon", "3"], ["workspaceIcon", "3: "],
                                    ["workspaceIcon", "6: " + SLACK + SHELL + BROWSER], ["workspaceIcon", "__i3_scratch"],
                                    ["workspaceIcon", None]),
                         ["", "", "", "", "", ""])

    def test_characters_count_a_character_above_the_basic_plane_once(self):
        self.assertEqual(self.calls(["characters", SLACK], ["characters", SLACK + "a"], ["characters", "abc"],
                                    ["characters", ""], ["characters", None], ["characters", "\ud800x"]),
                         [1, 2, 3, 0, 0, 2])

    def test_glyph_makes_any_code_point(self):
        self.assertEqual(self.calls(["glyph", 0xe795], ["glyph", 0xf04b1]), [SHELL, SLACK])

    def test_the_table_knows_the_common_applications(self):
        entries = self.call("table")
        self.assertGreaterEqual(len({glyph for _, glyph in entries}), 35)
        known = dict(entries)
        for app in (TERM, "foot", "firefox", "chromium", "slack", "thunderbird", "code", "mpv", "org.gnome.nautilus", "gimp"):
            self.assertIn(app, known)
        self.assertEqual(known[TERM], SHELL)
        self.assertEqual(known["slack"], SLACK)
        self.assertTrue(all(app == app.lower() for app, _ in entries))
        self.assertEqual(self.calls(*[["characters", glyph] for _, glyph in entries]), [1] * len(entries))

    def test_app_glyph_from_the_table_without_regard_to_case(self):
        mine = self.call("settings", None, None)
        self.assertEqual(self.calls(["appGlyph", "firefox", mine], ["appGlyph", "Firefox", mine], ["appGlyph", "SLACK", mine],
                                    ["appGlyph", "unknown.App", mine], ["appGlyph", "", mine], ["appGlyph", "firefox", None]),
                         [BROWSER, BROWSER, SLACK, "", "", BROWSER])

    def test_icons_token_adds_and_blanks(self):
        mine = self.call("settings", {"Example.Tool": "", "firefox": "", "slack": "  ", "bad": 3}, True)
        self.assertEqual(mine, {"glyphs": True, "icons": {"example.tool": "", "firefox": "", "slack": ""}})
        self.assertEqual(self.calls(["appGlyph", "example.tool", mine], ["appGlyph", "firefox", mine], ["appGlyph", "slack", mine],
                                    ["appGlyph", "chromium", mine]),
                         ["", "", "", ""])

    def test_glyphs_false_turns_the_table_and_the_token_off(self):
        off = self.call("settings", {"example.tool": ""}, False)
        self.assertEqual(self.calls(["appGlyph", "firefox", off], ["appGlyph", "example.tool", off]), ["", ""])
        self.assertEqual([self.call("settings", None, value)["glyphs"] for value in (True, None, "false", 0)], [True] * 4)

    def test_look_prefers_the_workspace_then_the_glyph_then_the_own_icon_then_the_letter(self):
        mine = self.call("settings", {"example.tool": ""}, True)
        off = self.call("settings", None, False)
        on_shell = {"workspace": "1: " + SHELL + " ", "appId": "firefox"}
        on_plain = {"workspace": "3", "appId": "firefox"}
        tool = {"workspace": "3", "appId": "example.tool"}
        self.assertEqual(self.calls(["look", on_shell, mine, True, "Firefox"], ["look", on_shell, off, False, "Firefox"],
                                    ["look", on_plain, mine, True, "Firefox"], ["look", on_plain, off, True, "Firefox"],
                                    ["look", tool, mine, True, "Tool"], ["look", tool, mine, False, "tool"],
                                    ["look", None, None, False, ""]),
                         [{"kind": "workspace", "text": SHELL}, {"kind": "workspace", "text": SHELL},
                          {"kind": "glyph", "text": BROWSER}, {"kind": "own", "text": ""},
                          {"kind": "own", "text": ""}, {"kind": "letter", "text": "T"},
                          {"kind": "letter", "text": "?"}])

    def test_patch_moves_the_focus_and_changes_a_title(self):
        windows = self.call("fromTree", TREE)
        moved = self.call("patch", windows, "focus", {"id": 21, "name": "logs"})
        self.assertEqual([w["id"] for w in moved if w["focused"]], [21])
        retitled = self.call("patch", windows, "title", {"id": 30, "name": "Weather"})
        self.assertEqual([w["title"] for w in retitled if w["id"] == 30], ["Weather"])
        self.assertEqual([w["id"] for w in retitled if w["focused"]], [10])

    def test_patch_asks_for_the_tree_otherwise(self):
        windows = self.call("fromTree", TREE)
        self.assertEqual(self.calls(["patch", windows, "new", {"id": 10}], ["patch", windows, "move", {"id": 10}],
                                    ["patch", windows, "focus", {"id": 99}], ["patch", windows, "focus", None],
                                    ["patch", None, "focus", {"id": 10}]),
                         [None, None, None, None, None])

    def test_focus_command_names_the_container(self):
        self.assertEqual(self.calls(["focusCommand", 21], ["focusCommand", 0], ["focusCommand", -1], ["focusCommand", 1.5],
                                    ["focusCommand", "21"], ["focusCommand", None]),
                         ["[con_id=21] focus", "[con_id=0] focus", "", "", "", ""])

    def test_card_lists_every_window_under_its_workspace(self):
        windows = self.call("fromTree", TREE)
        lines = self.call("cardLines", windows)
        self.assertEqual([{k: v for k, v in line.items() if k != "key"} for line in lines], [
            {"number": "1", "label": SHELL}, {"position": 0}, {"position": 1}, {"position": 2},
            {"number": "2", "label": BROWSER}, {"position": 3}, {"position": 4},
            {"number": "3", "label": ""}, {"position": 5},
            {"number": "", "label": "mail"}, {"position": 6},
            {"number": "Scratchpad", "label": ""}, {"position": 7},
        ])

    def test_icons_and_lines_keep_their_keys_when_focus_or_a_title_changes(self):
        windows = self.call("fromTree", TREE)
        retold = [{**win, "title": "another", "focused": not win["focused"]} for win in windows]
        for grouped in (False, True):
            keys = [icon["key"] for icon in self.call("arrange", windows, "all", "", grouped)]
            self.assertEqual(len(set(keys)), len(keys))
            self.assertEqual([icon["key"] for icon in self.call("arrange", retold, "all", "", grouped)], keys)
        keys = [line["key"] for line in self.call("cardLines", windows)]
        self.assertEqual(len(set(keys)), len(keys))
        self.assertEqual([line["key"] for line in self.call("cardLines", retold)], keys)
        self.assertEqual(keys[1], "w%s" % windows[0]["id"])

    def test_card_has_no_headings_without_workspaces(self):
        self.assertEqual(self.calls(["cardLines", DESK], ["cardLines", None]),
                         [[{"key": "w#%d" % i, "position": i} for i in range(5)], []])

    def test_pick_goes_to_the_one_after_the_active_window(self):
        self.assertEqual(self.calls(["pick", [False, True, False]], ["pick", [False, False, True]], ["pick", [True]]), [2, 0, 0])

    def test_pick_starts_at_the_first_while_none_is_active(self):
        self.assertEqual(self.calls(["pick", [False, False]], ["pick", []], ["pick", None]), [0, -1, -1])

    def test_app_name_prefers_the_desktop_entry(self):
        self.assertEqual(self.call("appName", TERM, " WezTerm "), "WezTerm")

    def test_app_name_without_an_entry(self):
        self.assertEqual(self.calls(["appName", TERM, ""], ["appName", "com.example.Editor", None], ["appName", "firefox", ""],
                                    ["appName", "python3.12", ""], ["appName", "org.example", ""], ["appName", "", ""],
                                    ["appName", None, None]),
                         ["wezterm", "Editor", "firefox", "python3.12", "org.example", "", ""])

    def test_initial_is_the_first_letter_or_digit(self):
        self.assertEqual(self.calls(["initial", "wezterm"], ["initial", "  _1password"], ["initial", "éditeur"], ["initial", ""], ["initial", None]),
                         ["W", "1", "É", "?", "?"])

    def test_caption_prefers_the_hovered_window(self):
        self.assertEqual(self.calls(["caption", {"title": "notes.txt", "name": "Editor"}, "WezTerm", "Windows"],
                                    ["caption", {"title": "  ", "name": "Editor"}, "WezTerm", "Windows"],
                                    ["caption", {"title": "", "name": ""}, "WezTerm", "Windows"],
                                    ["caption", None, "WezTerm", "Windows"],
                                    ["caption", None, "", "Windows"]),
                         ["notes.txt", "Editor", "Windows", "WezTerm", "Windows"])

    def test_listing_numbers_every_window_from_one(self):
        listed = json.loads(self.call("listing", [{"appId": TERM, "title": "ALPHA", "focused": True, "workspace": "1: " + SHELL + " "},
                                                  {"appId": None, "title": None, "focused": 1}]))
        self.assertEqual(listed, [{"position": 1, "appId": TERM, "title": "ALPHA", "active": True, "workspace": "1: " + SHELL + " "},
                                  {"position": 2, "appId": "", "title": "", "active": False, "workspace": ""}])
        self.assertEqual(self.call("listing", None), "[]")

    def test_refusal_names_what_is_wrong(self):
        self.assertEqual(self.calls(["refusal", 1, 3], ["refusal", 3, 3]), ["", ""])
        self.assertEqual(self.calls(["refusal", 0, 3], ["refusal", 4, 3], ["refusal", 1, 0], ["refusal", 1.5, 3],
                                    ["refusal", "NaN", 3], ["refusal", "2", 3]),
                         ["positions run from 1 to 3", "positions run from 1 to 3", "no windows", "not a position",
                          "not a position", "not a position"])


if __name__ == "__main__":
    unittest.main()
