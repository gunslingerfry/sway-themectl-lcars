"""Agent window tests: which session the agents IPC target's focus names, and the sway command for its window, from Modules/AgentWindow.js run with node.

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
LIBRARY = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "AgentWindow.js"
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

SESSIONS = [
    {"name": "auth refactor", "pid": 4100, "window": 41},
    {"name": "docs", "pid": 4200, "window": 0},
    {"name": "twin", "pid": 4300, "window": 43},
    {"name": "twin", "pid": 4400, "window": 44},
    {"name": "4100", "pid": 4500, "window": 45},
]


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipUnless(NODE, "node is not installed")
class AgentWindow(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LIBRARY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def picked(self, who, sessions=SESSIONS):
        """(the pid of the session picked or None, the reason)."""
        told = self.calls(["pick", sessions, who])[0]
        return (told["session"]["pid"] if told["session"] else None, told["reason"])

    def test_a_session_is_named_by_its_name_or_its_pid(self):
        self.assertEqual(self.picked("auth refactor"), (4100, ""))
        self.assertEqual(self.picked("  4200 "), (4200, ""))
        self.assertEqual(self.picked("Auth Refactor"), (4100, ""))         # any case, when nothing matches exactly

    def test_digits_are_a_pid_first_and_a_name_only_when_no_pid_matches(self):
        self.assertEqual(self.picked("4100"), (4100, ""))
        self.assertEqual(self.picked("4100", SESSIONS[4:]), (4500, ""))

    def test_a_name_that_matches_none_or_several_is_said_so(self):
        self.assertEqual(self.picked("nothing"), (None, "no session 'nothing'"))
        self.assertEqual(self.picked("twin"), (None, "2 sessions are named 'twin'; give a pid"))
        self.assertEqual(self.picked("4400"), (4400, ""))
        self.assertEqual(self.picked(""), (None, "name a session or a pid"))
        self.assertEqual(self.picked("docs", None), (None, "no session 'docs'"))

    def test_the_command_focuses_the_window_by_its_container_id(self):
        self.assertEqual(self.calls(["focusCommand", SESSIONS[0]], ["focusCommand", SESSIONS[1]], ["focusCommand", None],
                                    ["focusCommand", {"window": "41] kill; [con_id=1"}], ["focusCommand", {"window": 2.5}]),
                         ["[con_id=41] focus", "", "", "", ""])


if __name__ == "__main__":
    unittest.main()
