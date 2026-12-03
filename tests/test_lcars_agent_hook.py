"""Agent hook tests: lcars/bin/lcars-agent-hook fed the events Claude Code would send it.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

Each test pipes one or more events to the script with LCARS_AGENTS_DIR set to a temporary
directory, and reads the session's file there. No Claude Code is involved.
"""

import fcntl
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
BASH_RM = {"tool_name": "Bash", "tool_input": {"command": "rm -rf build"}}
READ_HOSTS = {"tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class AgentHook(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-hook-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.notes = self.tmp / "notes"
        self.env = {"PATH": "/usr/bin:/bin", "HOME": str(self.tmp), "LCARS_AGENTS_DIR": str(self.notes)}

    def send(self, event=None, raw=None, session="s1", args=()):
        """Pipe one event to the script. Returns the finished process."""
        text = raw if raw is not None else json.dumps({"session_id": session, **event})
        return subprocess.run([sys.executable, "-I", str(HOOK), *args], input=text, capture_output=True, text=True,
                              timeout=30, env=self.env)

    def event(self, name, **fields):
        return self.send({"hook_event_name": name, **fields})

    def note(self, session="s1"):
        return json.loads((self.notes / f"{session}.json").read_text())

    def age(self, session, seconds):
        then = time.time() - seconds
        os.utime(self.notes / f"{session}.json", (then, then))

    # --- what each event notes

    def test_a_prompt_is_noted_by_its_first_line_and_clears_the_turn_before(self):
        self.event("PreToolUse", **READ_HOSTS)
        self.event("Stop", last_assistant_message="Done with that.", background_tasks=[{"id": "t1"}])
        self.event("UserPromptSubmit", prompt="\n  fix the   build\nand then the tests")
        note = self.note()
        self.assertEqual((note["asked"], note["doing"], note["wants"], note["last"], note["tools"], note["tasks"]),
                         ("fix the build", "", "", "", 0, 0))
        self.assertAlmostEqual(note["began"], time.time() * 1000, delta=20000)

    def test_a_tool_call_is_noted_with_what_it_runs_on_and_counted(self):
        self.event("PreToolUse", tool_name="Bash", tool_input={"command": "make test\nmake lint"})
        self.assertEqual(self.note()["doing"], "Bash: make test")
        self.event("PreToolUse", tool_name="Bash", tool_input={"command": "make test", "description": "Run the tests"})
        self.assertEqual(self.note()["doing"], "Bash: Run the tests")
        self.event("PreToolUse", tool_name="Edit", tool_input={"file_path": f"{self.tmp}/src/a.py"})
        self.assertEqual(self.note()["doing"], "Edit: ~/src/a.py")
        self.event("PreToolUse", tool_name="mcp__thing__do", tool_input={"n": 3})
        self.assertEqual((self.note()["doing"], self.note()["tools"]), ("mcp__thing__do", 4))

    def test_a_finished_tool_call_is_no_longer_what_the_session_is_doing(self):
        self.event("PreToolUse", **READ_HOSTS)
        self.event("PostToolUse", **BASH_RM)                 # another call's end
        self.assertEqual(self.note()["doing"], "Read: /etc/hosts")
        self.event("PostToolUse", **READ_HOSTS)
        self.assertEqual(self.note()["doing"], "")

    def test_a_permission_request_is_noted_until_the_tool_has_run(self):
        self.event("PermissionRequest", **BASH_RM)
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.event("PostToolUse", **BASH_RM)
        self.assertEqual(self.note()["wants"], "")

    def test_a_permission_request_shows_the_command_and_not_its_description(self):
        self.event("PermissionRequest", tool_name="Bash", tool_input={"command": "rm -rf build", "description": "Tidy up"})
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")

    def test_another_tool_finishing_leaves_a_permission_request_standing(self):
        self.event("PermissionRequest", **BASH_RM)
        self.event("PostToolUse", **READ_HOSTS)
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.event("PermissionDenied", **BASH_RM)
        self.assertEqual(self.note()["wants"], "")

    def test_the_next_tool_call_clears_a_request_that_was_answered_with_a_no(self):
        self.event("PreToolUse", **BASH_RM)
        self.event("PermissionRequest", **BASH_RM)
        self.event("PreToolUse", **BASH_RM)                  # the same call again leaves it
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.event("PreToolUse", **READ_HOSTS)
        self.assertEqual(self.note()["wants"], "")

    def test_the_end_of_a_turn_notes_its_last_message_and_what_it_left_running(self):
        self.event("PreToolUse", **READ_HOSTS)
        self.event("Stop", last_assistant_message="The build is fixed.\n\nDetails follow.",
                   background_tasks=[{"id": "a", "type": "shell"}, {"id": "b", "type": "workflow"}])
        note = self.note()
        self.assertEqual((note["doing"], note["wants"], note["last"], note["tasks"]), ("", "", "The build is fixed.", 2))
        self.event("StopFailure", error="rate_limit")
        self.assertEqual((self.note()["last"], self.note()["tasks"]), ("rate_limit", 0))

    def test_the_permission_mode_is_noted_from_any_event(self):
        self.event("PreToolUse", permission_mode="plan", **READ_HOSTS)
        self.assertEqual(self.note()["mode"], "plan")
        self.event("Stop", permission_mode="auto")
        self.assertEqual(self.note()["mode"], "auto")

    def test_a_long_line_is_cut(self):
        self.event("UserPromptSubmit", prompt="x" * 1000)
        self.assertEqual(len(self.note()["asked"]), 200)
        self.assertTrue(self.note()["asked"].endswith("…"))

    # --- a session's start and end

    def test_a_new_session_forgets_what_an_older_one_with_its_id_left(self):
        self.event("UserPromptSubmit", prompt="old prompt")
        self.event("PermissionRequest", **BASH_RM)
        self.event("SessionStart", source="startup", session_title="auth refactor", model="claude-x-1")
        note = self.note()
        self.assertEqual((note.get("asked", ""), note.get("wants", ""), note["title"], note["model"]),
                         ("", "", "auth refactor", "claude-x-1"))

    def test_a_resumed_session_keeps_its_prompt_and_drops_what_it_was_in_the_middle_of(self):
        self.event("UserPromptSubmit", prompt="old prompt")
        self.event("PreToolUse", **BASH_RM)
        self.event("PermissionRequest", **BASH_RM)
        self.event("SessionStart", source="resume")
        note = self.note()
        self.assertEqual((note["asked"], note["doing"], note["wants"], note["tools"]), ("old prompt", "", "", 0))

    def test_a_compaction_changes_nothing_of_the_turn(self):
        self.event("UserPromptSubmit", prompt="long job")
        self.event("PreToolUse", **BASH_RM)
        self.event("SessionStart", source="compact")
        note = self.note()
        self.assertEqual((note["asked"], note["doing"], note["tools"]), ("long job", "Bash: rm -rf build", 1))

    def test_the_end_of_a_session_leaves_none_of_its_words(self):
        self.event("UserPromptSubmit", prompt="secret plan")
        self.event("SessionEnd", reason="other")
        self.assertEqual(sorted(self.note()), ["at", "ended"])
        self.assertNotIn("secret", (self.notes / "s1.json").read_text())

    def test_an_event_that_arrives_after_the_end_does_not_bring_the_session_back(self):
        self.event("UserPromptSubmit", prompt="hello")
        self.event("SessionEnd", reason="other")
        self.event("Stop", last_assistant_message="All done.")
        self.event("PreToolUse", **READ_HOSTS)
        self.assertEqual(sorted(self.note()), ["at", "ended"])
        self.event("SessionStart", source="resume")
        self.assertNotIn("ended", self.note())

    def test_an_event_that_changes_nothing_leaves_the_time_of_the_last_change(self):
        self.event("UserPromptSubmit", prompt="go", permission_mode="auto")
        self.event("Stop", last_assistant_message="Done.", permission_mode="auto")
        at = self.note()["at"]
        time.sleep(0.02)
        self.event("SessionStart", source="compact", permission_mode="auto")
        self.event("Stop", last_assistant_message="Done.", permission_mode="auto")
        self.assertEqual(self.note()["at"], at)
        self.event("Stop", last_assistant_message="Done.", permission_mode="plan")
        self.assertGreater(self.note()["at"], at)

    def test_a_first_event_that_notes_nothing_still_starts_the_file(self):
        self.event("SessionStart", source="startup")
        self.assertEqual(sorted(self.note()), ["at"])

    def test_the_end_of_a_session_that_was_never_noted_writes_nothing(self):
        self.event("SessionEnd", reason="other")
        self.assertEqual(list(self.notes.iterdir()), [])

    def test_ended_and_long_untouched_files_are_swept_when_a_session_starts_or_ends(self):
        for session in ("ended-old", "ended-new", "stale", "live"):
            self.send({"hook_event_name": "UserPromptSubmit", "prompt": "x"}, session=session)
        self.send({"hook_event_name": "SessionEnd"}, session="ended-old")
        self.send({"hook_event_name": "SessionEnd"}, session="ended-new")
        self.age("ended-old", 120)
        self.age("stale", 3 * 24 * 3600)
        self.age("live", 3600)
        (self.notes / "live.4242.tmp").write_text("left by a write that failed")
        self.event("SessionStart", source="startup")
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["ended-new.json", "live.json", "s1.json"])

    # --- the files

    def test_the_directory_and_the_file_are_for_their_owner_alone(self):
        self.event("UserPromptSubmit", prompt="hello")
        self.assertEqual(stat.S_IMODE(self.notes.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE((self.notes / "s1.json").stat().st_mode), 0o600)
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["s1.json"])

    def test_it_waits_for_the_lock_before_it_reads_or_writes(self):
        self.notes.mkdir()
        held = os.open(self.notes, os.O_RDONLY)
        fcntl.flock(held, fcntl.LOCK_EX)
        try:
            hook = subprocess.Popen([sys.executable, "-I", str(HOOK)], stdin=subprocess.PIPE, text=True, env=self.env)
            hook.stdin.write(json.dumps({"session_id": "s1", "hook_event_name": "UserPromptSubmit", "prompt": "hello"}))
            hook.stdin.close()
            time.sleep(0.6)
            self.assertIsNone(hook.poll(), "the hook finished while another held the lock")
            self.assertEqual(list(self.notes.iterdir()), [])
        finally:
            os.close(held)
        self.assertEqual(hook.wait(timeout=10), 0)
        self.assertEqual(self.note()["asked"], "hello")

    def test_events_that_arrive_together_leave_one_whole_file(self):
        import concurrent.futures
        self.event("UserPromptSubmit", prompt="go")
        events = [{"hook_event_name": "PermissionRequest", **BASH_RM}, {"hook_event_name": "PreToolUse", **BASH_RM}] * 6
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            list(pool.map(self.send, events))
        note = self.note()
        self.assertEqual((note["asked"], note["wants"], note["doing"], note["tools"]),
                         ("go", "Bash: rm -rf build", "Bash: rm -rf build", 6))
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["s1.json"])

    # --- it only observes

    def test_it_prints_nothing_and_exits_0_whatever_it_is_given(self):
        for raw in ("", "not json", "[]", "null", json.dumps({"hook_event_name": "Stop"}),
                    json.dumps({"session_id": "../escape", "hook_event_name": "Stop"}),
                    json.dumps({"session_id": "s1", "hook_event_name": "PreToolUse", "tool_input": "odd", "tool_name": 5}),
                    json.dumps({"session_id": "s1", "hook_event_name": "Stop", "background_tasks": "odd", "permission_mode": 7}),
                    json.dumps({"session_id": "s1", "hook_event_name": "SomethingNew"})):
            with self.subTest(given=raw[:30]):
                run = self.send(raw=raw)
                self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
        self.assertFalse((self.tmp / "escape.json").exists())

    def test_an_event_it_does_not_know_changes_nothing(self):
        self.event("UserPromptSubmit", prompt="hello")
        before = self.note()
        self.event("Notification", message="x", permission_mode="plan")
        self.assertEqual(self.note(), before)

    # --- in front of a status line

    def status(self, given, *command):
        return self.send(raw=given if isinstance(given, str) else json.dumps(given), args=("--status-line", *command))

    def test_a_status_line_notes_context_model_and_title_and_leaves_the_state_time_alone(self):
        self.event("Stop", last_assistant_message="Done.")
        at = self.note()["at"]
        time.sleep(0.02)
        self.status({"session_id": "s1", "session_name": "auth refactor", "model": {"id": "claude-x-1", "display_name": "X 1"},
                     "context_window": {"used_percentage": 41.6}})
        note = self.note()
        self.assertEqual((note["context"], note["model"], note["title"], note["last"], note["at"]),
                         (42, "X 1", "auth refactor", "Done.", at))

    def test_a_status_line_runs_the_command_it_is_given_on_the_same_input(self):
        given = json.dumps({"session_id": "s1", "context_window": {"used_percentage": 7}})
        run = self.status(given, "/bin/sh", "-c", "cat; echo ' <- seen'; exit 3")
        self.assertEqual((run.returncode, run.stdout), (3, given + " <- seen\n"))
        self.assertEqual(self.note()["context"], 7)

    def test_a_status_line_reports_a_command_ended_by_a_signal_as_a_shell_does(self):
        run = self.status({"session_id": "s1"}, "/bin/sh", "-c", "kill -9 $$")
        self.assertEqual(run.returncode, 137)

    def test_a_status_line_command_that_is_not_there_gets_one_line_and_127(self):
        run = self.status({"session_id": "s1", "context_window": {"used_percentage": 7}}, str(self.tmp / "missing"))
        self.assertEqual((run.returncode, run.stdout, len(run.stderr.splitlines())), (127, "", 1))
        self.assertIn("missing", run.stderr)
        self.assertEqual(self.note()["context"], 7)
        unrunnable = self.tmp / "plain-file"
        unrunnable.write_text("not a program")
        self.assertEqual(self.status({"session_id": "s1"}, str(unrunnable)).returncode, 126)

    def test_a_status_line_it_cannot_read_still_runs_the_command(self):
        for given in ("not json", "[]", json.dumps({"session_id": "../x", "context_window": "odd"})):
            with self.subTest(given=given[:20]):
                run = self.status(given, "/bin/sh", "-c", "cat >/dev/null; echo line")
                self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "line\n", ""))
        self.assertEqual(self.status({"session_id": "s1"}).stdout, "")

    def test_a_status_line_does_not_bring_an_ended_session_back(self):
        self.event("UserPromptSubmit", prompt="hello")
        self.event("SessionEnd")
        self.status({"session_id": "s1", "session_name": "late", "context_window": {"used_percentage": 50}})
        self.assertEqual(sorted(self.note()), ["at", "ended"])


if __name__ == "__main__":
    unittest.main()
