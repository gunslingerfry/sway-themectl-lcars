"""Agent hook tests: lcars/bin/lcars-agent-hook fed the events Claude Code would send it.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

Each test pipes one or more events to the hook with LCARS_AGENTS_DIR set to a temporary
directory, and reads the session's file there. No Claude Code is involved.
"""

import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
HOOK = ROOT / "lcars" / "bin" / "lcars-agent-hook"


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class AgentHook(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-hook-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.notes = self.tmp / "notes"

    def send(self, event, raw=None):
        """Pipe one event to the hook. Returns the finished process."""
        text = raw if raw is not None else json.dumps({"session_id": "s1", **event})
        return subprocess.run([sys.executable, "-I", str(HOOK)], input=text, capture_output=True, text=True, timeout=30,
                              env={"PATH": "/usr/bin:/bin", "HOME": str(self.tmp), "LCARS_AGENTS_DIR": str(self.notes)})

    def note(self, session="s1"):
        return json.loads((self.notes / f"{session}.json").read_text())

    def test_a_prompt_is_noted_by_its_first_line_and_clears_the_rest(self):
        self.send({"hook_event_name": "Stop", "last_assistant_message": "Done with that."})
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "\n  fix the   build\nand then the tests"})
        note = self.note()
        self.assertEqual((note["asked"], note["doing"], note["wants"], note["last"]), ("fix the build", "", "", ""))

    def test_a_tool_call_is_noted_with_what_it_runs_on(self):
        self.send({"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": "make test\nmake lint"}})
        self.assertEqual(self.note()["doing"], "Bash: make test")
        self.send({"hook_event_name": "PreToolUse", "tool_name": "Bash",
                   "tool_input": {"command": "make test", "description": "Run the tests"}})
        self.assertEqual(self.note()["doing"], "Bash: Run the tests")
        self.send({"hook_event_name": "PreToolUse", "tool_name": "Edit", "tool_input": {"file_path": f"{self.tmp}/src/a.py"}})
        self.assertEqual(self.note()["doing"], "Edit: ~/src/a.py")
        self.send({"hook_event_name": "PreToolUse", "tool_name": "mcp__thing__do", "tool_input": {"n": 3}})
        self.assertEqual(self.note()["doing"], "mcp__thing__do")

    def test_a_permission_request_is_noted_until_the_tool_has_run(self):
        self.send({"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "rm -rf build"}})
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.send({"hook_event_name": "PostToolUse", "tool_name": "Bash", "tool_input": {"command": "rm -rf build"}})
        self.assertEqual(self.note()["wants"], "")

    def test_a_permission_request_shows_the_command_and_not_its_description(self):
        self.send({"hook_event_name": "PermissionRequest", "tool_name": "Bash",
                   "tool_input": {"command": "rm -rf build", "description": "Tidy up"}})
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")

    def test_another_tool_finishing_leaves_a_permission_request_standing(self):
        self.send({"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "rm -rf build"}})
        self.send({"hook_event_name": "PostToolUse", "tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}})
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.send({"hook_event_name": "PermissionDenied", "tool_name": "Bash", "tool_input": {"command": "rm -rf build"}})
        self.assertEqual(self.note()["wants"], "")

    def test_events_that_arrive_together_all_land(self):
        import concurrent.futures
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "go"})
        events = [{"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "make"}},
                  {"hook_event_name": "PreToolUse", "tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}}] * 6
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            list(pool.map(self.send, events))
        note = self.note()
        self.assertEqual((note["asked"], note["wants"], note["doing"]), ("go", "Bash: make", "Read: /etc/hosts"))
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["s1.json"])

    def test_the_end_of_a_turn_notes_its_last_message_and_clears_what_it_was_doing(self):
        self.send({"hook_event_name": "PreToolUse", "tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}})
        self.send({"hook_event_name": "Stop", "last_assistant_message": "The build is fixed.\n\nDetails follow."})
        note = self.note()
        self.assertEqual((note["doing"], note["wants"], note["last"]), ("", "", "The build is fixed."))

    def test_a_long_line_is_cut(self):
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "x" * 1000})
        self.assertEqual(len(self.note()["asked"]), 200)
        self.assertTrue(self.note()["asked"].endswith("…"))

    def test_a_title_is_kept_when_the_session_has_one(self):
        self.send({"hook_event_name": "SessionStart", "source": "startup", "session_title": "auth refactor"})
        self.assertEqual(self.note()["title"], "auth refactor")

    def test_the_end_of_a_session_removes_its_file(self):
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "hello"})
        self.send({"hook_event_name": "SessionEnd", "reason": "other"})
        self.assertFalse((self.notes / "s1.json").exists())

    def test_the_directory_and_the_file_are_for_their_owner_alone(self):
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "hello"})
        self.assertEqual(stat.S_IMODE(self.notes.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE((self.notes / "s1.json").stat().st_mode), 0o600)
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["s1.json"])

    def test_a_session_start_drops_files_untouched_for_two_days(self):
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "old"}, raw=json.dumps(
            {"session_id": "old", "hook_event_name": "UserPromptSubmit", "prompt": "old"}))
        long_ago = time.time() - 3 * 24 * 3600
        os.utime(self.notes / "old.json", (long_ago, long_ago))
        self.send({"hook_event_name": "SessionStart", "source": "startup"})
        self.assertFalse((self.notes / "old.json").exists())
        self.assertTrue((self.notes / "s1.json").exists())

    def test_it_prints_nothing_and_exits_0_whatever_it_is_given(self):
        for raw in ("", "not json", "[]", "null", json.dumps({"hook_event_name": "Stop"}),
                    json.dumps({"session_id": "../escape", "hook_event_name": "Stop"}),
                    json.dumps({"session_id": "s1", "hook_event_name": "PreToolUse", "tool_input": "odd", "tool_name": 5}),
                    json.dumps({"session_id": "s1", "hook_event_name": "SomethingNew"})):
            with self.subTest(given=raw[:30]):
                run = self.send({}, raw=raw)
                self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
        self.assertFalse((self.tmp / "escape.json").exists())

    def test_an_event_it_does_not_know_changes_nothing(self):
        self.send({"hook_event_name": "UserPromptSubmit", "prompt": "hello"})
        before = self.note()
        self.send({"hook_event_name": "Notification", "message": "x"})
        self.assertEqual(self.note(), before)


if __name__ == "__main__":
    unittest.main()
