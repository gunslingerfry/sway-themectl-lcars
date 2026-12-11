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
# A stand-in for swaymsg: prints $TREE, or fails as swaymsg does without a sway to ask.
SWAYMSG = """#!/bin/sh
[ -n "${TREE:-}" ] && [ -f "$TREE" ] || { echo "Unable to connect to $SWAYSOCK" >&2; exit 1; }
cat "$TREE"
"""
READ_HOSTS = {"tool_name": "Read", "tool_input": {"file_path": "/etc/hosts"}}


def sway_tree(*windows, focus=None):
    """A sway tree, cut down to what matters, with one workspace holding windows given as
    (container id, app id, pid); the window whose id is focus has focus. An app id that starts
    with "x11:" is an X11 window's class instead."""
    def view(con, app, pid):
        own = {"window_properties": {"class": app[4:]}, "app_id": None} if app.startswith("x11:") else {"app_id": app}
        return {"id": con, "type": "con", "pid": pid, "focused": con == focus, "nodes": [], "floating_nodes": [], **own}
    workspace = {"id": 3, "type": "workspace", "focused": focus is None, "nodes": [view(*w) for w in windows[:-1]],
                 "floating_nodes": [view(*windows[-1])] if windows else []}
    output = {"id": 2, "type": "output", "nodes": [workspace], "floating_nodes": []}
    return {"id": 1, "type": "root", "focused": False, "nodes": [output], "floating_nodes": []}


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

    def test_another_call_made_with_it_leaves_a_permission_request_standing(self):
        self.event("PreToolUse", **BASH_RM)
        self.event("PermissionRequest", **BASH_RM)
        self.event("PreToolUse", **READ_HOSTS)               # its sibling in the batch, arriving late
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.assertGreater(self.note()["waited"], 0)

    def test_the_end_of_the_batch_clears_a_request_that_was_answered_with_a_no(self):
        self.event("PreToolUse", **BASH_RM)
        self.event("PermissionRequest", **BASH_RM)
        self.event("PostToolBatch", tool_calls=[dict(BASH_RM, tool_use_id="t1")])
        note = self.note()
        self.assertEqual((note["wants"], note["waited"], note["doing"]), ("", 0, ""))

    def test_the_end_of_a_turn_notes_its_last_message_and_what_it_left_running(self):
        self.event("PreToolUse", **READ_HOSTS)
        self.event("Stop", last_assistant_message="The build is fixed.\n\nDetails follow.",
                   background_tasks=[{"id": "a", "type": "shell"}, {"id": "b", "type": "workflow"}])
        note = self.note()
        self.assertEqual((note["doing"], note["wants"], note["last"], note["tasks"], note["kinds"]),
                         ("", "", "The build is fixed.\nDetails follow.", 2, ["shell", "workflow"]))
        self.event("StopFailure", error="rate_limit")
        self.assertEqual((self.note()["last"], self.note()["tasks"]), ("rate_limit", 0))

    def test_the_last_message_is_kept_by_its_end(self):
        message = "\n".join(["Line %d of a long report." % n for n in range(1, 9)] + [
            "", "```", "list L2 of L3", "```", "", "  Answers   received: 0/1  ", "", "1. " + "x" * 400, "", "  "])
        self.event("Stop", last_assistant_message=message)
        kept = self.note()["last"].split("\n")
        self.assertEqual(kept[:4], ["Line 7 of a long report.", "Line 8 of a long report.", "list L2 of L3", "Answers received: 0/1"])
        self.assertEqual((len(kept), len(kept[4]), kept[4][:4], kept[4][-1]), (5, 200, "1. x", "…"))
        self.event("Stop", last_assistant_message="Only one line.")
        self.assertEqual(self.note()["last"], "Only one line.")
        self.event("Stop", last_assistant_message="```\n```")
        self.assertEqual(self.note()["last"], "")
        self.event("Stop", last_assistant_message="``` is how a fence opens")
        self.assertEqual(self.note()["last"], "``` is how a fence opens")

    def test_the_permission_mode_is_noted_from_any_event(self):
        self.event("PreToolUse", permission_mode="plan", **READ_HOSTS)
        self.assertEqual(self.note()["mode"], "plan")
        self.event("Stop", permission_mode="auto")
        self.assertEqual(self.note()["mode"], "auto")

    def test_a_long_line_is_cut(self):
        self.event("UserPromptSubmit", prompt="x" * 1000)
        self.assertEqual(len(self.note()["asked"]), 200)
        self.assertTrue(self.note()["asked"].endswith("…"))

    # --- who began the turn, and how it went

    def test_a_background_tasks_report_begins_a_turn_without_replacing_your_prompt(self):
        self.event("UserPromptSubmit", prompt="fix the build")
        self.event("Stop", last_assistant_message="Started it in the background.")
        self.event("UserPromptSubmit", prompt="<task-notification>\n<task-id>w1</task-id>\n</task-notification>")
        note = self.note()
        self.assertEqual((note["asked"], note["woken"], note["last"]), ("fix the build", True, ""))
        self.event("UserPromptSubmit", prompt="and now the tests")
        self.assertEqual((self.note()["asked"], self.note()["woken"]), ("and now the tests", False))

    def test_the_end_of_a_turn_notes_when_it_ended_and_how_long_it_took(self):
        self.event("UserPromptSubmit", prompt="go")
        time.sleep(0.05)
        self.event("Stop", last_assistant_message="Done.")
        note = self.note()
        self.assertAlmostEqual(note["rested"], time.time() * 1000, delta=20000)
        self.assertTrue(40 <= note["took"] < 20000, note["took"])

    def test_a_failed_tool_call_is_counted(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PreToolUse", **BASH_RM)
        self.event("PostToolUseFailure", **BASH_RM)
        self.event("PreToolUse", **READ_HOSTS)
        self.event("PostToolUse", **READ_HOSTS)
        self.assertEqual((self.note()["tools"], self.note()["failed"]), (2, 1))
        self.event("UserPromptSubmit", prompt="again")
        self.assertEqual(self.note()["failed"], 0)

    # --- waiting for you

    def test_a_question_is_noted_until_it_is_answered(self):
        ask = {"tool_name": "AskUserQuestion",
               "tool_input": {"questions": [{"question": "Which library?"}, {"question": "And which version?"}]}}
        self.event("PreToolUse", **ask)
        note = self.note()
        self.assertEqual(note["asks"], "Which library? (and 1 more)")
        self.assertAlmostEqual(note["waited"], time.time() * 1000, delta=20000)
        self.event("PostToolUse", **ask)
        self.assertEqual((self.note()["asks"], self.note()["waited"]), ("", 0))

    def test_a_plan_put_up_for_approval_is_noted(self):
        self.event("PreToolUse", tool_name="ExitPlanMode", tool_input={"plan": "## Refactor auth\n1. Extract"})
        self.assertEqual(self.note()["asks"], "Approve the plan: Refactor auth")
        self.event("PreToolUse", tool_name="ExitPlanMode", tool_input={})
        self.assertEqual(self.note()["asks"], "Approve the plan")
        self.event("Stop")
        self.assertEqual((self.note()["asks"], self.note()["waited"]), ("", 0))

    def test_a_question_that_was_refused_goes_when_the_session_moves_on(self):
        self.event("PreToolUse", tool_name="ExitPlanMode", tool_input={"plan": "Refactor auth"})
        self.event("PreToolUse", agent_id="a1", **READ_HOSTS)                     # a subagent's call says nothing of it
        self.assertEqual(self.note()["asks"], "Approve the plan: Refactor auth")
        self.event("PreToolUse", **READ_HOSTS)
        self.assertEqual((self.note()["asks"], self.note()["waited"]), ("", 0))

    def test_the_wait_is_timed_from_the_permission_request_to_its_answer(self):
        self.event("PreToolUse", **BASH_RM)
        self.assertEqual(self.note()["waited"], 0)
        self.event("PermissionRequest", **BASH_RM)
        self.assertGreater(self.note()["waited"], 0)
        self.event("PostToolUse", **BASH_RM)
        self.assertEqual(self.note()["waited"], 0)

    # --- subagents and compaction

    def test_a_subagent_is_listed_while_it_runs(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("SubagentStart", agent_id="a2", agent_type="reviewer")
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")       # resumed: still one
        self.assertEqual(self.note()["subs"], {"a1": "Explore", "a2": "reviewer"})
        self.event("SubagentStop", agent_id="a1", agent_type="Explore")
        self.assertEqual(self.note()["subs"], {"a2": "reviewer"})

    def test_a_subagents_tool_call_is_counted_but_is_not_what_the_session_is_doing(self):
        self.event("PreToolUse", tool_name="Agent", tool_input={"description": "Review the hook"}, permission_mode="auto")
        self.event("PreToolUse", agent_id="a1", permission_mode="plan", **READ_HOSTS)
        self.event("PostToolUse", agent_id="a1", tool_name="Agent", tool_input={"description": "Review the hook"})
        note = self.note()
        self.assertEqual((note["doing"], note["tools"], note["mode"]), ("Agent: Review the hook", 2, "auto"))

    def test_a_subagents_permission_request_stands_until_its_own_batch_ends(self):
        self.event("PermissionRequest", agent_id="a1", **BASH_RM)
        self.event("PreToolUse", agent_id="a2", **READ_HOSTS)
        self.event("PostToolBatch", tool_calls=[])                                # the session's own batch
        self.event("PostToolBatch", agent_id="a2", tool_calls=[])
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")
        self.event("PostToolBatch", agent_id="a1", tool_calls=[])
        self.assertEqual(self.note()["wants"], "")

    def test_the_end_of_a_turn_drops_subagents_unless_one_runs_in_the_background(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("Stop", background_tasks=[{"id": "t", "type": "subagent"}, {"id": "u", "type": "shell"}])
        self.assertEqual((self.note()["subs"], self.note()["kinds"]), ({"a1": "Explore"}, ["subagent", "shell"]))
        self.event("Stop", background_tasks=[{"id": "u", "type": "shell"}])
        self.assertEqual(self.note()["subs"], {})

    def test_a_switch_of_model_is_noted(self):
        self.event("SessionStart", source="startup", model="claude-x-1")
        self.event("PostModelSwitch", from_model="claude-x-1", to_model="claude-y-2", requested_model="y", source="command")
        self.assertEqual(self.note()["model"], "claude-y-2")
        self.event("PostModelSwitch", from_model="claude-y-2", to_model=None, source="auto")
        self.assertEqual(self.note()["model"], "claude-y-2")

    def test_a_compaction_is_noted_while_it_runs(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PreCompact", trigger="auto")
        self.assertAlmostEqual(self.note()["compacting"], time.time() * 1000, delta=20000)
        self.event("PostCompact", trigger="auto")
        self.assertEqual(self.note()["compacting"], 0)
        for ender in ({"hook_event_name": "Stop"}, {"hook_event_name": "SessionStart", "source": "compact"},
                      {"hook_event_name": "UserPromptSubmit", "prompt": "next"}):
            with self.subTest(ended_by=ender["hook_event_name"]):
                self.event("PreCompact", trigger="manual")
                self.assertGreater(self.note()["compacting"], 0)
                self.send(ender)
                self.assertEqual(self.note()["compacting"], 0)
        self.assertEqual(self.note()["asked"], "next")

    def test_the_sessions_next_tool_call_ends_a_compaction_whose_end_was_never_told(self):
        self.event("PreCompact", trigger="auto")
        self.event("PreToolUse", agent_id="a1", **READ_HOSTS)                     # a subagent runs on through one
        self.assertGreater(self.note()["compacting"], 0)
        self.event("PreToolUse", **READ_HOSTS)
        self.assertEqual(self.note()["compacting"], 0)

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

    def test_an_event_that_changes_nothing_is_not_written(self):
        self.event("UserPromptSubmit", prompt="go", permission_mode="auto")
        self.event("Stop", last_assistant_message="Done.", permission_mode="auto")
        before = self.note()
        time.sleep(0.02)
        self.event("SessionStart", source="compact", permission_mode="auto")
        self.event("PostToolUse", **READ_HOSTS)
        self.assertEqual(self.note(), before)

    def test_a_first_event_that_notes_nothing_still_starts_the_file(self):
        self.event("SessionStart", source="startup")
        self.assertEqual(sorted(self.note()), ["at", "waited"])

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

    # --- the window you were in

    def with_sway(self, tree):
        """Puts a stand-in swaymsg first on PATH that answers with tree."""
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir(exist_ok=True)
        (bin_dir / "swaymsg").write_text(SWAYMSG)
        (bin_dir / "swaymsg").chmod(0o755)
        (self.tmp / "tree.json").write_text(json.dumps(tree))
        self.env.update(PATH=f"{bin_dir}:/usr/bin:/bin", SWAYSOCK=str(self.tmp / "sway.sock"), TREE=str(self.tmp / "tree.json"))

    def test_a_prompt_notes_the_window_in_focus_as_it_was_sent(self):
        self.with_sway(sway_tree((40, "org.wezfurlong.wezterm", 900001), (41, "firefox", 900002), focus=40))
        self.event("UserPromptSubmit", prompt="go")
        self.assertEqual(self.note()["window"], {"con": 40, "app": "org.wezfurlong.wezterm"})
        self.with_sway(sway_tree((40, "org.wezfurlong.wezterm", 900001), (52, "x11:XTerm", 900003), focus=52))
        self.event("UserPromptSubmit", prompt="again")
        self.assertEqual(self.note()["window"], {"con": 52, "app": "XTerm"})     # a floating X11 window

    def test_only_a_prompt_of_yours_notes_the_window(self):
        self.with_sway(sway_tree((40, "foot", 900001), (41, "kitty", 900002), focus=40))
        self.event("UserPromptSubmit", prompt="go")
        self.with_sway(sway_tree((40, "foot", 900001), (41, "kitty", 900002), focus=41))
        self.event("UserPromptSubmit", prompt="<task-notification>\n<task-id>w1</task-id>\n</task-notification>")
        self.event("PreToolUse", **READ_HOSTS)
        self.event("Stop", last_assistant_message="Done.")
        self.event("SessionStart", source="compact")
        self.assertEqual(self.note()["window"], {"con": 40, "app": "foot"})

    def test_a_resumed_or_new_session_forgets_its_window(self):
        for source in ("resume", "startup", "clear"):
            with self.subTest(source=source):
                self.with_sway(sway_tree((40, "foot", 900001), focus=40))
                self.event("UserPromptSubmit", prompt="go")
                self.event("SessionStart", source=source)
                self.assertNotIn("window", self.note())

    def test_without_sway_or_a_focused_window_nothing_is_noted_and_the_old_note_stays(self):
        self.with_sway(sway_tree((40, "foot", 900001), focus=40))
        self.event("UserPromptSubmit", prompt="go")
        for name, change in (("no SWAYSOCK", {"SWAYSOCK": ""}), ("no swaymsg", {"PATH": str(self.tmp / "empty")}),
                             ("sway gone", {"TREE": ""}), ("not json", None), ("nothing focused", "tree"),
                             ("no window", "empty")):
            with self.subTest(name):
                self.with_sway(sway_tree((40, "foot", 900001), (41, "kitty", 900002), focus=41))
                if change == "tree":
                    (self.tmp / "tree.json").write_text(json.dumps(sway_tree((41, "kitty", 900002))))
                elif change == "empty":
                    (self.tmp / "tree.json").write_text(json.dumps(sway_tree(focus=None)))
                elif change is None:
                    (self.tmp / "tree.json").write_text("{not json")
                else:
                    self.env.update(change)
                run = self.event("UserPromptSubmit", prompt="next")
                self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
                self.assertEqual((self.note()["window"], self.note()["asked"]), ({"con": 40, "app": "foot"}, "next"))

    def test_a_prompt_from_elsewhere_is_told_by_the_window_of_the_hooks_own_forebear(self):
        # This test's own process stands for the terminal that runs the session: the hook is its child.
        mine = os.getpid()
        self.with_sway(sway_tree((40, "foot", mine), (41, "kitty", 900002), focus=41))
        self.event("UserPromptSubmit", prompt="queued, and sent while you were in kitty")
        self.assertNotIn("window", self.note())
        self.with_sway(sway_tree((40, "foot", mine), (44, "foot", mine), (41, "kitty", 900002), focus=44))
        self.event("UserPromptSubmit", prompt="from its own second window")
        self.assertEqual(self.note()["window"], {"con": 44, "app": "foot"})

    # --- it only observes

    def test_it_prints_nothing_and_exits_0_whatever_it_is_given(self):
        for raw in ("", "not json", "[]", "null", json.dumps({"hook_event_name": "Stop"}),
                    json.dumps({"session_id": "../escape", "hook_event_name": "Stop"}),
                    json.dumps({"session_id": "s1", "hook_event_name": "PreToolUse", "tool_input": "odd", "tool_name": 5}),
                    json.dumps({"session_id": "s1", "hook_event_name": "Stop", "background_tasks": "odd", "permission_mode": 7}),
                    json.dumps({"session_id": "s1", "hook_event_name": "SubagentStart", "agent_id": 5, "agent_type": []}),
                    json.dumps({"session_id": "s1", "hook_event_name": "PreToolUse", "tool_name": "AskUserQuestion",
                                "tool_input": {"questions": "odd"}}),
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


if __name__ == "__main__":
    unittest.main()
