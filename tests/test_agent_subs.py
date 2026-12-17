"""Agent subagent tests: what the agents card says of a session's subagents, from Popups/AgentSubs.js run with node.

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
LIBRARY = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Popups" / "AgentSubs.js"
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


RUNNING = {"id": "r1", "state": "running", "kind": "Explore", "label": "Find the callers", "phase": "", "model": "claude-haiku-4-5-20251001",
           "doing": "Grep: note_event", "wants": "Bash: rm -rf build", "last": "", "began": 1, "seen": 2, "took": 0,
           "tools": 3, "failed": 1}
DONE = dict(RUNNING, id="d1", state="done", label="", kind="workflow-subagent", phase="Review", model="sonnet", doing="",
            wants="", last="one\ntwo", tools=1, failed=0, took=5000)
ENDED = dict(DONE, id="e1", state="ended", last="")
QUIET = dict(RUNNING, id="q1", state="quiet", doing="", wants="")


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipUnless(NODE, "node is not installed")
class AgentSubs(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LIBRARY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_the_line_says_how_many_and_how_many_have_finished(self):
        self.assertEqual(self.calls(["summary", [RUNNING]], ["summary", [RUNNING, DONE, ENDED, QUIET]], ["summary", None]),
                         ["1 subagent", "4 subagents  ·  3 finished", "0 subagents"])

    def test_each_subagent_is_keyed_once_by_its_id_in_the_lists_order(self):
        subs = [RUNNING, DONE, dict(RUNNING, label="again"), {"id": ""}, None, {"id": 7}]
        keys, by = self.calls(["keys", subs], ["byKey", subs])
        self.assertEqual(keys, ["r1", "d1", "7"])
        self.assertEqual((by["r1"]["label"], sorted(by)), ("Find the callers", ["7", "d1", "r1"]))

    def test_a_row_names_it_by_its_words_else_its_kind_and_its_model_in_short(self):
        self.assertEqual(self.calls(["name", RUNNING], ["name", DONE], ["name", {}], ["shortModel", RUNNING["model"]],
                                    ["shortModel", "sonnet"], ["shortModel", "claude-opus-4-5[1m]"], ["shortModel", None]),
                         ["Find the callers", "workflow-subagent", "subagent", "haiku", "sonnet", "opus", ""])

    def test_a_model_in_short_is_its_family_in_the_older_naming_and_behind_a_providers_prefix_too(self):
        self.assertEqual(self.calls(["shortModel", "claude-3-5-haiku-20241022"], ["shortModel", "claude-3-7-sonnet-20250219"],
                                    ["shortModel", "us.anthropic.claude-sonnet-4-5-20250929-v1:0"],
                                    ["shortModel", "Claude-Opus-4-1"], ["shortModel", "claude-mystery-2"]),
                         ["haiku", "sonnet", "sonnet", "opus", "mystery"])

    def test_a_row_says_what_it_waits_for_does_or_how_it_stopped(self):
        self.assertEqual(self.calls(["now", RUNNING, False], ["now", RUNNING, True], ["now", dict(RUNNING, doing=""), False],
                                    ["now", DONE, True], ["now", ENDED, False], ["now", QUIET, False], ["now", None, False]),
                         ["Grep: note_event", "Bash: rm -rf build", "running", "done", "ended without a word", "quiet", ""])

    def test_the_details_say_only_what_there_is(self):
        running, waiting, done, ended, quiet = self.calls(["details", RUNNING, False], ["details", RUNNING, True],
                                                          ["details", DONE, False], ["details", ENDED, False],
                                                          ["details", QUIET, False])
        told = lambda lines: [(line["label"], line["text"]) for line in lines]
        self.assertEqual(told(running), [("About", "Find the callers"), ("Kind", "Explore"),
                                         ("Model", "claude-haiku-4-5-20251001"), ("Tools", "3 tool calls, 1 failed"),
                                         ("Now", "Grep: note_event")])
        self.assertEqual(told(waiting)[-1], ("Wants", "Bash: rm -rf build"))
        self.assertEqual(told(done), [("Kind", "workflow-subagent"), ("Phase", "Review"), ("Model", "sonnet"),
                                      ("Tools", "1 tool call"), ("Last", "one\ntwo")])
        self.assertEqual(told(ended)[-1], ("Ended", "without a word: interrupted or killed"))
        self.assertEqual(told(quiet)[-1], ("Quiet", "no event for over 30 minutes"))
        self.assertEqual(self.calls(["details", None, False]), [[]])


if __name__ == "__main__":
    unittest.main()
