"""Windows block tests: which windows Modules/Windows.js shows, their order and groups, where a click goes, and its words, run with node.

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

TERM = "org.wezfurlong.wezterm"
# Four windows over two screens, as the compositor announced them; the third has no app id.
DESK = [
    {"appId": TERM, "screens": ["DP-1"]},
    {"appId": "firefox", "screens": ["DP-2"]},
    {"appId": "", "screens": ["DP-1"]},
    {"appId": TERM, "screens": ["DP-2", "DP-1"]},
    {"appId": "", "screens": ["DP-2"]},
]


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

    def test_every_window_keeps_the_compositors_order(self):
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
                         [{"appId": "", "members": [0]}, {"appId": "", "members": [1]}])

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
        listed = json.loads(self.call("listing", [{"appId": TERM, "title": "ALPHA", "active": True},
                                                  {"appId": None, "title": None, "active": 1}]))
        self.assertEqual(listed, [{"position": 1, "appId": TERM, "title": "ALPHA", "active": True},
                                  {"position": 2, "appId": "", "title": "", "active": False}])
        self.assertEqual(self.call("listing", None), "[]")

    def test_refusal_names_what_is_wrong(self):
        self.assertEqual(self.calls(["refusal", 1, 3], ["refusal", 3, 3]), ["", ""])
        self.assertEqual(self.calls(["refusal", 0, 3], ["refusal", 4, 3], ["refusal", 1, 0], ["refusal", 1.5, 3],
                                    ["refusal", "NaN", 3], ["refusal", "2", 3]),
                         ["positions run from 1 to 3", "positions run from 1 to 3", "no windows", "not a position",
                          "not a position", "not a position"])


if __name__ == "__main__":
    unittest.main()
