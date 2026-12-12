"""Agent directory tests: what the agents block and its card call a configuration directory, from Modules/AgentDirs.js run with node.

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
LIBRARY = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "AgentDirs.js"
NODE = shutil.which("node")
HOME = "/home/someone"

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


@unittest.skipUnless(NODE, "node is not installed")
class AgentDirs(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LIBRARY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False, timeout=30)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def names(self, dirs, chosen=None):
        return self.calls(["names", dirs, chosen, HOME])[0]

    def test_the_rule_takes_the_last_part_less_a_dot_and_a_claude_prefix(self):
        self.assertEqual(self.calls(["ruleName", "~/.claude"], ["ruleName", "~/.config/claude-personal"],
                                    ["ruleName", "/srv/team"], ["ruleName", "~/.claude-work"]),
                         ["claude", "personal", "team", "work"])

    def test_a_directory_named_exactly_claude_dash_keeps_its_name(self):
        self.assertEqual(self.calls(["ruleName", "~/claude-"], ["ruleName", "~/.claude-"]), ["claude-", "claude-"])

    def test_a_trailing_slash_is_no_part_of_the_name(self):
        self.assertEqual(self.calls(["ruleName", "~/.config/claude-personal/"])[0], "personal")
        self.assertEqual(self.names(["~/.config/claude-personal//"]), {"~/.config/claude-personal": "personal"})

    def test_the_home_directory_itself_and_the_root_keep_their_paths(self):
        self.assertEqual(self.calls(["ruleName", "~"], ["ruleName", "/"]), ["~", "/"])
        self.assertEqual(self.names([HOME, HOME + "/"]), {"~": "~"})

    def test_paths_are_written_as_the_helper_writes_them(self):
        self.assertEqual(self.calls(["tidy", HOME + "/.config/./claude-x/", HOME], ["tidy", "/srv//team", HOME],
                                    ["tidy", HOME + "other/x", HOME], ["tidy", "relative/x", HOME], ["tidy", None, HOME],
                                    ["tidy", "~/x", ""]),
                         ["~/.config/claude-x", "/srv/team", HOME + "other/x", "", "", "~/x"])

    def test_one_directory_only_is_named_by_the_rule(self):
        self.assertEqual(self.names(["~/.claude"]), {"~/.claude": "claude"})

    def test_the_default_and_another_directory(self):
        self.assertEqual(self.names(["~/.claude", "~/.config/claude-personal"]),
                         {"~/.claude": "claude", "~/.config/claude-personal": "personal"})

    def test_a_chosen_name_wins_over_the_rule_whichever_way_its_directory_is_written(self):
        chosen = {HOME + "/.config/claude-personal/": "Home", "~/.claude": "  work  ", "~/elsewhere": "unused"}
        self.assertEqual(self.names(["~/.claude", "~/.config/claude-personal"], chosen),
                         {"~/.claude": "work", "~/.config/claude-personal": "Home"})

    def test_a_blank_or_wrong_chosen_name_falls_back_to_the_rule(self):
        self.assertEqual(self.names(["~/.claude", "~/b/.claude-x"], {"~/.claude": " ", "~/b/.claude-x": 3}),
                         {"~/.claude": "claude", "~/b/.claude-x": "x"})
        self.assertEqual(self.names(["~/.claude"], ["~/.claude"]), {"~/.claude": "claude"})

    def test_directories_that_would_share_a_name_keep_their_paths(self):
        self.assertEqual(self.names(["~/.claude", "~/a/claude-team", "/srv/.team", "~/.config/claude-personal"]),
                         {"~/.claude": "claude", "~/a/claude-team": "~/a/claude-team", "/srv/.team": "/srv/.team",
                          "~/.config/claude-personal": "personal"})

    def test_a_chosen_name_that_clashes_keeps_both_paths_and_one_can_settle_a_clash(self):
        self.assertEqual(self.names(["~/.claude", "~/.config/claude-personal"], {"~/.claude": "personal"}),
                         {"~/.claude": "~/.claude", "~/.config/claude-personal": "~/.config/claude-personal"})
        self.assertEqual(self.names(["~/a/claude-team", "/srv/.team"], {"/srv/.team": "shared"}),
                         {"~/a/claude-team": "team", "/srv/.team": "shared"})

    def test_a_directory_named_twice_is_one_directory(self):
        self.assertEqual(self.names(["~/.claude", HOME + "/.claude/", "", 5]), {"~/.claude": "claude"})

    def test_the_directories_weighed_are_those_the_helper_asked_else_those_of_the_sessions(self):
        asked = ["~/.claude", "~/.config/claude-personal"]
        sessions = [{"dir": "~/.claude", "dirs_asked": asked}, {"dir": "~/.claude", "dirs_asked": asked}]
        self.assertEqual(self.calls(["asked", sessions], ["asked", [{"dir": "~/a"}, {"dir": "~/a"}, {"dir": "~/b"}]],
                                    ["asked", []], ["asked", None]),
                         [asked, ["~/a", "~/a", "~/b"], [], []])

    def test_a_directory_the_helper_did_not_ask_cannot_take_a_name_from_one_it_did(self):
        # "~/old/.claude" was refused (no .claude.json), so only the default one is asked and keeps "claude".
        sessions = [{"dir": "~/.claude", "dirs_asked": ["~/.claude"]}]
        asked = self.calls(["asked", sessions])[0]
        self.assertEqual(self.names(asked), {"~/.claude": "claude"})
        # A directory asked that has no session still keeps another from the name.
        asked = self.calls(["asked", [{"dir": "~/.claude", "dirs_asked": ["~/.claude", "~/old/.claude"]}]])[0]
        self.assertEqual(self.names(asked), {"~/.claude": "~/.claude", "~/old/.claude": "~/old/.claude"})


if __name__ == "__main__":
    unittest.main()
