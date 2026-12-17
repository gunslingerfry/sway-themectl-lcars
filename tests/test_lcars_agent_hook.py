"""Agent hook tests: lcars/bin/lcars-agent-hook fed the events Claude Code would send it.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

Each test pipes one or more events to the script with LCARS_AGENTS_DIR set to a temporary
directory, and reads the session's file there. No Claude Code is involved.
"""

import fcntl
import importlib.util
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from importlib.machinery import SourceFileLoader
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


def theme(home, **agents):
    """Gives home an active theme whose agents token holds agents."""
    generated = home / ".config" / "themes" / "active" / "generated"
    generated.mkdir(parents=True, exist_ok=True)
    (generated / "theme.json").write_text(json.dumps({"agents": agents}))


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class AgentHook(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-hook-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.notes = self.tmp / "notes"
        self.env = {"PATH": "/usr/bin:/bin", "HOME": str(self.tmp), "LCARS_AGENTS_DIR": str(self.notes),
                    "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent"}
        theme(self.tmp, notify=False)       # these tests run the real PATH: nothing may be sent

    def send(self, event=None, raw=None, session="s1", args=(), cwd=None):
        """Pipe one event to the script. Returns the finished process."""
        text = raw if raw is not None else json.dumps({"session_id": session, **event})
        return subprocess.run([sys.executable, "-I", str(HOOK), *args], input=text, capture_output=True, text=True,
                              timeout=30, env=self.env, cwd=cwd)

    def test_a_projects_own_python_and_modules_do_not_reach_it(self):
        project = self.tmp / "project"
        project.mkdir()
        (project / "json.py").write_text("raise RuntimeError('the project has a json of its own')\n")
        for name in ("python", "python3"):
            (project / name).write_text("#!/bin/sh\necho 'the wrong Python' >&2\nexit 1\n")
            (project / name).chmod(0o755)
        env = dict(self.env, PATH=f"{project}:{self.env['PATH']}", PYTHONPATH=str(project), PYTHONHOME=str(project))
        event = {"session_id": "s1", "hook_event_name": "UserPromptSubmit", "prompt": "Make it so", "cwd": str(project)}
        run = subprocess.run([str(HOOK)], input=json.dumps(event), capture_output=True, text=True, timeout=30,
                             env=env, cwd=project)
        self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
        self.assertEqual(json.loads((self.notes / "s1.json").read_text())["asked"], "Make it so")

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

    def sub(self, agent, session="s1"):
        """The running subagent's entry, less the times, which are checked on their own."""
        entry = dict(self.note(session)["subs"][agent])
        for key in ("began", "seen"):
            self.assertAlmostEqual(entry.pop(key), time.time() * 1000, delta=20000)
        return entry

    def test_a_subagent_is_listed_while_it_runs(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("SubagentStart", agent_id="a2", agent_type="reviewer")
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")       # resumed: still one
        self.assertEqual(sorted(self.note()["subs"]), ["a1", "a2"])
        self.assertEqual(self.sub("a1"), {"kind": "Explore", "doing": "", "tools": 0, "failed": 0, "label": "",
                                          "phase": "", "model": "", "looked": 2})
        self.event("SubagentStop", agent_id="a1", agent_type="Explore")
        self.assertEqual(sorted(self.note()["subs"]), ["a2"])

    def test_a_subagents_own_calls_are_noted_in_its_entry(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("PreToolUse", agent_id="a1", agent_type="Explore", **READ_HOSTS)
        self.assertEqual((self.sub("a1")["doing"], self.sub("a1")["tools"]), ("Read: /etc/hosts", 1))
        self.event("PostToolUse", agent_id="a1", **BASH_RM)                     # another call's end
        self.assertEqual(self.sub("a1")["doing"], "Read: /etc/hosts")
        self.event("PostToolUseFailure", agent_id="a1", **READ_HOSTS)
        self.assertEqual((self.sub("a1")["doing"], self.sub("a1")["failed"]), ("", 1))
        self.event("PreToolUse", agent_id="a1", tool_name="Bash", tool_input={"command": "make", "description": "Build it"})
        self.event("PreToolUse", agent_id="a2", **BASH_RM)                      # one that was never started
        self.assertEqual((self.sub("a1")["doing"], self.sub("a1")["tools"]), ("Bash: Build it", 2))
        self.assertEqual(sorted(self.note()["subs"]), ["a1"])
        self.event("PostToolBatch", agent_id="a1", tool_calls=[])
        self.assertEqual(self.sub("a1")["doing"], "")
        self.assertEqual((self.note()["tools"], self.note()["failed"], self.note().get("doing", "")), (3, 1, ""))

    def test_an_event_of_a_subagent_notes_when_it_came(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        note = self.note()
        note["subs"]["a1"].update(began=1000, seen=2000)
        (self.notes / "s1.json").write_text(json.dumps(note))
        self.event("PostToolBatch", agent_id="a1", tool_calls=[])
        entry = self.note()["subs"]["a1"]
        self.assertEqual(entry["began"], 1000)
        self.assertAlmostEqual(entry["seen"], time.time() * 1000, delta=20000)

    def test_a_subagent_that_stops_moves_to_the_finished_with_its_time_and_its_last_lines(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("PreToolUse", agent_id="a1", **READ_HOSTS)
        self.event("PostToolUseFailure", agent_id="a1", **READ_HOSTS)
        note = self.note()
        note["subs"]["a1"]["began"] -= 90000
        (self.notes / "s1.json").write_text(json.dumps(note))
        self.event("SubagentStop", agent_id="a1", agent_type="Explore", agent_transcript_path="/nowhere/agent-a1.jsonl",
                   last_assistant_message="Found it.\n\n```\nx = 1\n```\nIt is in   the hook." + "!" * 300)
        note = self.note()
        self.assertEqual(note["subs"], {})
        [done] = note["finished"]
        self.assertAlmostEqual(done.pop("took"), 90000, delta=20000)
        self.assertGreater(done.pop("began"), 0)
        self.assertEqual(done, {"id": "a1", "kind": "Explore", "label": "", "phase": "", "model": "", "tools": 1,
                                "failed": 1, "state": "done",
                                "last": "Found it.\nx = 1\nIt is in the hook." + "!" * 181 + "…"})

    def test_a_report_handed_back_is_a_subagents_last_word_and_no_tool_call(self):
        self.event("UserPromptSubmit", prompt="go")
        handed = {"tool_name": "SubagentHandback", "tool_input": {"message": "Two callers.\n\nBoth are fine."}}
        for agent in ("a1", "a2", "a3"):
            self.event("SubagentStart", agent_id=agent, agent_type="Explore")
        for agent in ("a1", "a2"):
            self.event("PreToolUse", agent_id=agent, **READ_HOSTS)
            self.event("PreToolUse", agent_id=agent, **handed)
            self.event("PostToolUse", agent_id=agent, **handed)
        self.assertEqual((self.note()["tools"], self.note()["subs"]["a1"]["tools"], self.note()["subs"]["a1"]["doing"]), (2, 1, ""))
        self.event("SubagentStop", agent_id="a1", agent_type="Explore", last_assistant_message="Handed back.")
        self.event("PreToolUse", agent_id="a3", tool_name="SubagentHandback", tool_input="odd")
        self.event("SubagentStop", agent_id="a3", agent_type="Explore", last_assistant_message="Nothing.")
        self.event("Stop", background_tasks=[])
        self.assertEqual([(item["id"], item["last"], item["tools"]) for item in self.note()["finished"]],
                         [("a1", "Two callers.\nBoth are fine.", 1), ("a3", "Nothing.", 0), ("a2", "Two callers.\nBoth are fine.", 1)])
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")     # sent back to work: its next word is a new one
        self.event("SubagentStop", agent_id="a1", agent_type="Explore", last_assistant_message="Still two.")
        self.assertEqual(self.note()["finished"][-1]["last"], "Still two.")

    def test_only_the_newest_twenty_finished_are_kept(self):
        for n in range(23):
            self.event("SubagentStart", agent_id=f"a{n}", agent_type="Explore")
            self.event("SubagentStop", agent_id=f"a{n}", agent_type="Explore", last_assistant_message=f"done {n}")
        self.assertEqual([item["id"] for item in self.note()["finished"]], [f"a{n}" for n in range(3, 23)])

    def test_a_finished_subagent_that_begins_again_runs_once_more(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("SubagentStop", agent_id="a1", agent_type="Explore", last_assistant_message="Half done.")
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.assertEqual((sorted(self.note()["subs"]), self.note()["finished"]), (["a1"], []))

    def test_a_subagent_that_begins_again_keeps_what_it_had(self):
        made = self.meta("a1", {"description": "Find the callers", "workflowPhase": "Survey", "model": "haiku"})
        self.start("a1")
        self.event("PreToolUse", agent_id="a1", **BASH_RM)
        self.event("PostToolUseFailure", agent_id="a1", **BASH_RM)
        self.event("PreToolUse", agent_id="a1", **READ_HOSTS)
        note = self.note()
        note["subs"]["a1"]["began"] = 1000
        (self.notes / "s1.json").write_text(json.dumps(note))
        self.event("SubagentStart", agent_id="a1")                                 # its kind not told again
        entry = self.note()["subs"]["a1"]
        self.assertEqual({key: entry[key] for key in ("kind", "began", "tools", "failed", "doing")},
                         {"kind": "Explore", "began": 1000, "tools": 2, "failed": 1, "doing": "Read: /etc/hosts"})
        self.event("SubagentStop", agent_id="a1")
        made.unlink()                                                              # its words come from finished now
        self.start("a1")
        self.assertEqual((self.told("a1"), self.note()["finished"]), (("Find the callers", "Survey", "haiku"), []))

    def test_a_finished_entry_keeps_only_words_and_never_a_negative_time(self):
        self.notes.mkdir()
        (self.notes / "s1.json").write_text(json.dumps({
            "subs": {"a1": {"kind": "Explore", "label": 5, "phase": ["x"], "model": None,
                            "began": int(time.time() * 1000) + 3_600_000}},
            "finished": ["odd", {"id": "f0", "kind": "Plan", "began": 1, "took": 5, "state": "done"}, None]}))
        self.event("SubagentStop", agent_id="a1", last_assistant_message="ok")
        finished = self.note()["finished"]
        self.assertEqual([item["id"] for item in finished], ["f0", "a1"])
        self.assertEqual((finished[1]["took"], finished[1]["kind"]), (0, "Explore"))
        self.assertEqual([key for key in ("label", "phase", "model") if key in finished[1]], [])

    def test_an_id_over_128_characters_is_left_out(self):
        self.meta("a" * 128, {"description": "Long id"})
        self.meta("b" * 129, {"description": "Too long"})
        self.start("a" * 128)
        self.start("b" * 129)
        self.assertEqual(list(self.note()["subs"]), ["a" * 128])
        self.assertEqual(self.told("a" * 128)[0], "Long id")

    def test_a_stop_of_an_agent_that_never_started_adds_nothing(self):
        self.event("UserPromptSubmit", prompt="go")
        before = self.note()
        for kind in ("", "general-purpose"):            # Claude Code's own helpers
            self.event("SubagentStop", agent_id="internal", agent_type=kind, last_assistant_message="summary")
        self.assertEqual(self.note(), before)

    def test_the_finished_go_at_your_next_prompt_or_a_new_session_and_stay_at_a_tasks_report(self):
        def finish_one():
            self.event("SubagentStart", agent_id="a1", agent_type="Explore")
            self.event("SubagentStop", agent_id="a1", agent_type="Explore")
        finish_one()
        self.event("UserPromptSubmit", prompt="<task-notification>\n<task-id>t1</task-id>\n</task-notification>")
        self.event("SessionStart", source="compact")
        self.assertEqual(len(self.note()["finished"]), 1)
        self.event("UserPromptSubmit", prompt="next")
        self.assertEqual(self.note()["finished"], [])
        for source in ("resume", "startup", "clear"):
            with self.subTest(source=source):
                finish_one()
                self.event("SessionStart", source=source)
                self.assertEqual(self.note().get("finished", []), [])
                self.assertEqual(self.note().get("subs", {}), {})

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

    def test_the_end_of_a_turn_ends_subagents_unless_one_may_run_in_the_background(self):
        self.event("SubagentStart", agent_id="a1", agent_type="Explore")
        self.event("SubagentStart", agent_id="a2", agent_type="workflow-subagent")
        self.event("Stop", background_tasks=[{"id": "t", "type": "subagent"}, {"id": "u", "type": "shell"}])
        self.assertEqual((sorted(self.note()["subs"]), self.note()["kinds"]), (["a1", "a2"], ["subagent", "shell"]))
        self.event("Stop", background_tasks=[{"id": "w", "type": "workflow"}])
        self.assertEqual(sorted(self.note()["subs"]), ["a1", "a2"])
        self.event("Stop", background_tasks=[{"id": f"s{n}", "type": "shell"} for n in range(50)] + [{"id": "t", "type": "subagent"}])
        self.assertEqual((sorted(self.note()["subs"]), len(self.note()["kinds"])), (["a1", "a2"], 50))
        self.event("Stop", last_assistant_message="No list of tasks given.")
        self.assertEqual(sorted(self.note()["subs"]), ["a1", "a2"])
        self.event("Stop", background_tasks=[{"id": "u", "type": "shell"}, {"id": "m", "type": "teammate"}])
        note = self.note()
        self.assertEqual(note["subs"], {})
        self.assertEqual([(item["id"], item["kind"], item["state"], item["last"]) for item in note["finished"]],
                         [("a1", "Explore", "ended", ""), ("a2", "workflow-subagent", "ended", "")])
        self.event("Stop", background_tasks=[])
        self.assertEqual(len(self.note()["finished"]), 2)

    def test_at_most_the_newest_twenty_ended_ones_are_kept_oldest_first_timed_to_their_last_event(self):
        self.notes.mkdir()
        subs = {f"a{n}": {"kind": "Explore", "began": 1000 * n + 1000, "seen": 1000 * n + 1500} for n in reversed(range(25))}
        (self.notes / "s1.json").write_text(json.dumps({"subs": subs}))
        self.event("Stop", background_tasks=[])
        finished = self.note()["finished"]
        self.assertEqual([item["id"] for item in finished], [f"a{n}" for n in range(5, 25)])
        self.assertEqual({(item["state"], item["took"]) for item in finished}, {("ended", 500)})

    def test_an_old_note_that_kept_only_kinds_still_reads(self):
        self.notes.mkdir()
        (self.notes / "s1.json").write_text(json.dumps({"asked": "go", "subs": {"a1": "Explore", "a2": "reviewer"}}))
        self.event("PreToolUse", agent_id="a1", **READ_HOSTS)
        entry = self.note()["subs"]["a1"]
        self.assertEqual((entry["kind"], entry["doing"], entry["tools"]), ("Explore", "Read: /etc/hosts", 1))
        self.event("SubagentStop", agent_id="a2", agent_type="reviewer", last_assistant_message="ok")
        note = self.note()
        self.assertEqual((sorted(note["subs"]), note["finished"][0]["kind"], note["finished"][0]["took"]),
                         (["a1"], "reviewer", 0))
        (self.notes / "s1.json").write_text(json.dumps({"subs": {"a1": "Explore", "a2": 7}}))
        self.event("Stop", background_tasks=[])
        self.assertEqual([(item["id"], item["kind"]) for item in self.note()["finished"]],
                         [("a1", "Explore"), ("a2", "subagent")])

    def test_at_most_two_hundred_subagents_are_kept_running(self):
        self.notes.mkdir()
        (self.notes / "s1.json").write_text(json.dumps({"subs": {f"a{n}": "Explore" for n in range(200)}}))
        self.event("SubagentStart", agent_id="extra", agent_type="Explore")
        self.event("SubagentStart", agent_id="a5", agent_type="reviewer")     # one already there begins again
        subs = self.note()["subs"]
        self.assertEqual((len(subs), "extra" in subs, subs["a5"]["kind"]), (200, False, "reviewer"))

    # --- the meta file beside a subagent's transcript

    def transcript(self, session="s1"):
        return self.tmp / "projects" / f"{session}.jsonl"

    def meta(self, agent, given, workflow=None, session="s1"):
        """Writes agent's meta file where Claude Code keeps it; returns its path."""
        folder = self.tmp / "projects" / session / "subagents"
        folder = folder / "workflows" / workflow if workflow else folder
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / f"agent-{agent}.meta.json"
        path.write_text(given if isinstance(given, str) else json.dumps(given))
        return path

    def start(self, agent, kind="Explore", **more):
        return self.event("SubagentStart", agent_id=agent, agent_type=kind, transcript_path=str(self.transcript()), **more)

    def told(self, agent):
        entry = self.note()["subs"][agent]
        return entry["label"], entry["phase"], entry["model"]

    def test_the_meta_file_gives_a_subagents_label_phase_and_model_in_either_place(self):
        self.meta("a1", {"agentType": "Explore", "description": "Find the callers", "model": "haiku"})
        self.meta("a2", {"agentType": "workflow-subagent", "description": "review:behaviour\nand more",
                         "workflowPhase": "Review", "model": "sonnet"}, workflow="wf-7")
        self.start("a1")
        self.start("a2", "workflow-subagent")
        self.assertEqual(self.told("a1"), ("Find the callers", "", "haiku"))
        self.assertEqual(self.told("a2"), ("review:behaviour", "Review", "sonnet"))
        self.event("SubagentStop", agent_id="a2", transcript_path=str(self.transcript()))
        done = self.note()["finished"][0]
        self.assertEqual((done["label"], done["phase"], done["model"]), ("review:behaviour", "Review", "sonnet"))

    def test_at_its_stop_the_meta_file_is_looked_for_beside_its_transcript(self):
        self.start("a1")
        beside = self.tmp / "elsewhere" / "agent-a1.jsonl"
        beside.parent.mkdir()
        (beside.parent / "agent-a1.meta.json").write_text(json.dumps({"description": "Late words"}))
        self.event("SubagentStop", agent_id="a1", agent_transcript_path=str(beside))
        self.assertEqual(self.note()["finished"][0]["label"], "Late words")

    def test_the_meta_file_is_looked_for_while_the_label_is_missing_three_times_at_most(self):
        self.start("a1")
        self.assertEqual((self.told("a1"), self.note()["subs"]["a1"]["looked"]), (("", "", ""), 1))
        self.meta("a1", {"description": "Written after it started"})
        self.event("PreToolUse", agent_id="a1", transcript_path=str(self.transcript()), **READ_HOSTS)
        self.assertEqual((self.told("a1")[0], self.note()["subs"]["a1"]["looked"]), ("Written after it started", 2))
        self.meta("a1", {"description": "Changed later"})
        self.event("PostToolUse", agent_id="a1", transcript_path=str(self.transcript()), **READ_HOSTS)
        self.assertEqual(self.told("a1")[0], "Written after it started")          # found once: not read again
        self.start("a2")
        for _ in range(2):
            self.event("PreToolUse", agent_id="a2", transcript_path=str(self.transcript()), **READ_HOSTS)
        self.meta("a2", {"description": "Too late"})
        self.event("PreToolUse", agent_id="a2", transcript_path=str(self.transcript()), **READ_HOSTS)
        self.assertEqual((self.told("a2")[0], self.note()["subs"]["a2"]["looked"]), ("", 3))
        self.event("SubagentStop", agent_id="a2", transcript_path=str(self.transcript()))
        self.assertEqual(self.note()["finished"][0]["label"], "")                 # its stop does not look a fourth time

    def test_a_bad_meta_file_or_id_gives_nothing_and_never_holds_the_hook_up(self):
        real = self.meta("good", {"description": "Fine words", "model": "haiku"})
        cases = {
            "missing": None,
            "notjson": "{not json",
            "alist": json.dumps(["description", "x"]),
            "oddfields": json.dumps({"description": 5, "workflowPhase": ["x"], "model": None}),
            "huge": json.dumps({"description": "x", "pad": "y" * 20000}),
            "binary": b"\xff\xfe\x00",
            "link": "link",
            "fifo": "fifo",
            "folder": "folder",
            "deep": "[" * 8000 + "]" * 8000,
        }
        for agent, given in cases.items():
            with self.subTest(agent):
                path = self.tmp / "projects" / "s1" / "subagents" / f"agent-{agent}.meta.json"
                if given == "link":
                    path.symlink_to(real)
                elif given == "fifo":
                    os.mkfifo(path)
                elif given == "folder":
                    path.mkdir()
                elif isinstance(given, bytes):
                    path.write_bytes(given)
                elif given is not None:
                    path.write_text(given)
                began = time.monotonic()
                run = self.start(agent)
                self.assertLess(time.monotonic() - began, 10)
                self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
                self.assertEqual(self.told(agent), ("", "", ""))
        for agent in ("../good", "go od", "a/b"):
            with self.subTest(agent=agent):
                self.meta("good", {"description": "Fine words"})
                run = self.event("SubagentStart", agent_id=agent, agent_type="Explore",
                                 transcript_path=str(self.transcript()).replace("s1.jsonl", "s1/subagents/x.jsonl"))
                self.assertEqual((run.returncode, run.stderr), (0, ""))
                self.assertEqual(self.told(agent), ("", "", ""))
        for path in ("relative/s1.jsonl", str(self.tmp / "s1.txt"), "/nul\u0000/s1.jsonl", 7):
            with self.subTest(transcript=path):
                run = self.event("SubagentStart", agent_id="good", agent_type="Explore", transcript_path=path)
                self.assertEqual((run.returncode, run.stderr), (0, ""))
        self.start("good")
        self.assertEqual(self.told("good"), ("", "", ""))           # three looks spent on bad paths above

    def test_a_meta_file_is_never_read_through_a_bad_path_or_id_though_one_is_there(self):
        """Each case has a meta file where a looser rule would find it."""
        fits = json.dumps({"description": "Just fits", "pad": ""})
        self.meta("fits", fits.replace('"pad": ""', '"pad": "' + "y" * (16384 - len(fits)) + '"'))
        self.meta("over", fits.replace('"pad": ""', '"pad": "' + "y" * (16385 - len(fits)) + '"'))
        for agent in ("fits", "over", "rel", "ext", "x.y", "brel", "bname", "first"):
            self.meta(agent, {"description": "Read"}) if agent not in ("fits", "over") else None
        elsewhere = self.tmp / "elsewhere"
        elsewhere.mkdir()
        for agent, words in (("brel", "Read"), ("bname", "Read"), ("first", "Beside")):
            (elsewhere / f"agent-{agent}.meta.json").write_text(json.dumps({"description": words}))
        self.start("fits")
        self.start("over")
        self.start("x.y")
        self.send({"hook_event_name": "SubagentStart", "agent_id": "rel", "agent_type": "Explore",
                   "transcript_path": "projects/s1.jsonl"}, cwd=self.tmp)
        self.event("SubagentStart", agent_id="ext", agent_type="Explore", transcript_path=str(self.tmp / "projects" / "s1.jsonx"))
        self.event("SubagentStart", agent_id="nul", agent_type="Explore", transcript_path="/nul\u0000/s1.jsonl",
                   agent_transcript_path="/nul\u0000/agent-nul.jsonl")
        self.assertEqual({agent: self.told(agent)[0] for agent in ("fits", "over", "x.y", "rel", "ext", "nul")},
                         {"fits": "Just fits", "over": "", "x.y": "", "rel": "", "ext": "", "nul": ""})
        for agent in ("brel", "bname", "first"):
            self.event("SubagentStart", agent_id=agent, agent_type="Explore")
        self.send({"hook_event_name": "SubagentStop", "agent_id": "brel", "agent_transcript_path": "elsewhere/agent-brel.jsonl"},
                  cwd=self.tmp)
        self.event("SubagentStop", agent_id="bname", agent_transcript_path=str(elsewhere / "other.jsonl"))
        self.event("SubagentStop", agent_id="first", agent_transcript_path=str(elsewhere / "agent-first.jsonl"),
                   transcript_path=str(self.transcript()))
        self.assertEqual([(item["id"], item["label"]) for item in self.note()["finished"]],
                         [("brel", ""), ("bname", ""), ("first", "Beside")])

    def test_the_newest_workflow_folders_are_looked_in_and_a_link_among_them_is_not(self):
        workflows = self.tmp / "projects" / "s1" / "subagents" / "workflows"
        self.meta("w1", {"description": "In the newest"}, workflow="wf-new")   # made first, so last in some listings
        for n in range(200):
            (workflows / f"wf-{n:03d}").mkdir()
        then = time.time() - 3600
        for folder in workflows.iterdir():
            if folder.name != "wf-new":
                os.utime(folder, (then, then))
        self.meta("w3", {"description": "In the oldest"}, workflow="wf-000")
        os.utime(workflows / "wf-000", (then - 60, then - 60))
        self.start("w1", "workflow-subagent")
        self.start("w3", "workflow-subagent")
        self.assertEqual((self.told("w1")[0], self.told("w3")[0]), ("In the newest", ""))   # past the newest 64
        elsewhere = self.tmp / "elsewhere"
        elsewhere.mkdir()
        (elsewhere / "agent-w2.meta.json").write_text(json.dumps({"description": "Through a link"}))
        (workflows / "wf-link").symlink_to(elsewhere)
        self.start("w2", "workflow-subagent")
        self.assertEqual(self.told("w2")[0], "")

    def test_two_hooks_at_once_count_a_subagents_calls_whole(self):
        import concurrent.futures
        self.meta("a1", {"description": "Busy one"})
        self.start("a1")
        events = [{"hook_event_name": "PreToolUse", "agent_id": "a1", "transcript_path": str(self.transcript()), **READ_HOSTS},
                  {"hook_event_name": "PostToolUseFailure", "agent_id": "a1", **BASH_RM}] * 6
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            list(pool.map(self.send, events))
        entry = self.note()["subs"]["a1"]
        self.assertEqual((entry["tools"], entry["failed"], entry["label"]), (6, 6, "Busy one"))
        self.assertEqual(sorted(path.name for path in self.notes.iterdir()), ["s1.json"])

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
        self.assertEqual((note["subs"], note["finished"]), ({}, []))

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


# Stand-ins for the programs bin/lcars-agent-notify runs. Each writes what it was given to $CALLS,
# one JSON list a line. notify-send takes its own pid for the notification's id and, as $NOTIFY says:
# "hold" (the default) shows it until a stand-in bus tool closes it or it is interrupted; "click"
# has its default action invoked at once; "fail" is notify-send with no bus to reach; "silent" a
# notification service that never answers.
STAND_IN = f"#!{sys.executable} -I\n" + """import json, os, signal, sys, time
from pathlib import Path
calls = Path(os.environ["CALLS"])
def record(*what):
    with calls.open("a") as out:
        out.write(json.dumps(list(what)) + "\\n")
name, args = Path(sys.argv[0]).name, sys.argv[1:]
record(name, *args)
"""
NOTIFY_SEND = STAND_IN + """how = os.environ.get("NOTIFY", "hold")
if how == "fail":
    sys.exit(1)
if how == "silent":
    time.sleep(60)
    sys.exit(0)
me = os.getpid()
def interrupted(*_):
    record("interrupted", me)
    sys.exit(0)
signal.signal(signal.SIGINT, interrupted)
print(me, flush=True)
if how == "click":
    print("default", flush=True)
    record("closed", me)
    sys.exit(0)
for _ in range(1200):
    if calls.with_name(f"closed-{me}").exists():
        record("closed", me)
        sys.exit(0)
    time.sleep(0.05)
"""
BUS_TOOL = STAND_IN + """calls.with_name(f"closed-{args[-1]}").touch()
"""
SWAY = STAND_IN + """if args == ["-t", "get_tree"]:
    print(Path(os.environ["TREE"]).read_text())
elif args == ["-t", "get_seats"]:
    print(json.dumps([{"name": "seat0", "focus": int(os.environ.get("FOCUS") or 0)}]))
"""
ASK = {"tool_name": "AskUserQuestion", "tool_input": {"questions": [{"question": "Which branch holds the secret fix?"}]}}
PLAN = {"tool_name": "ExitPlanMode", "tool_input": {"plan": "# Rotate the private key"}}


class AgentNotify(unittest.TestCase):
    """The notifications the hook sends through bin/lcars-agent-notify, with stand-ins for all it runs."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-notify-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.addCleanup(self.end_helpers)
        self.notes = self.tmp / "notes"
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.calls = self.tmp / "calls"
        self.calls.touch()
        for name, text in (("notify-send", NOTIFY_SEND), ("gdbus", BUS_TOOL), ("busctl", BUS_TOOL), ("swaymsg", SWAY)):
            (self.bin / name).write_text(text)
            (self.bin / name).chmod(0o755)
        self.helpers = set()
        # Only the stand-ins are on PATH, and there is no bus to reach: nothing here can send a real notification.
        self.env = {"PATH": str(self.bin), "HOME": str(self.tmp), "LCARS_AGENTS_DIR": str(self.notes),
                    "CALLS": str(self.calls), "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent"}

    def end_helpers(self):
        """Ends, as the hook would, any helper a test left running, and waits for it."""
        for pid in self.helpers:
            try:
                os.kill(pid, 15)
            except OSError:
                pass
        for pid in self.helpers:
            self.gone(pid, seconds=20)

    def event(self, name, session="s1", **fields):
        """Pipe one event to the hook; returns how long it took, in seconds."""
        began = time.monotonic()
        run = subprocess.run([sys.executable, "-I", str(HOOK)], capture_output=True, text=True, timeout=30, env=self.env,
                             input=json.dumps({"session_id": session, "hook_event_name": name, "cwd": "/work/alpha", **fields}))
        self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))
        shown = self.note(session).get("notified") if (self.notes / f"{session}.json").exists() else None
        if isinstance(shown, dict):
            self.helpers.add(shown["pid"])
        return time.monotonic() - began

    def note(self, session="s1"):
        return json.loads((self.notes / f"{session}.json").read_text())

    def called(self):
        return [json.loads(line) for line in self.calls.read_text().splitlines() if line]

    def sent(self):
        """The notify-send calls so far: their arguments."""
        return [call[1:] for call in self.called() if call[0] == "notify-send"]

    def wait_for(self, test, what, seconds=10):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if test():
                return
            time.sleep(0.05)
        self.fail(f"waited {seconds} s for {what}; calls: {self.called()}")

    def sends(self, count):
        self.wait_for(lambda: len(self.sent()) >= count, f"{count} notification(s)")
        time.sleep(0.2)
        self.assertEqual(len(self.sent()), count)

    def gone(self, pid, seconds=10):
        """Waits until pid has ended."""
        def ended():
            try:
                return Path(f"/proc/{pid}/stat").read_text().split(") ")[1][0] in "ZX"
            except OSError:
                return True
        self.wait_for(ended, f"helper {pid} to end", seconds)

    def closed(self):
        return [call[1] for call in self.called() if call[0] == "closed"]

    def long_turn(self, minutes, session="s1"):
        """Makes the session's turn look as if it began minutes ago."""
        note = self.note(session)
        note["began"] -= int(minutes * 60000)
        (self.notes / f"{session}.json").write_text(json.dumps(note))

    # --- what is sent, and what it says

    def test_a_permission_request_sends_one_notification_that_names_the_session_and_not_the_command(self):
        self.event("UserPromptSubmit", prompt="clean up the build", session_title="auth refactor")
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        args = self.sent()[0]
        self.assertEqual(args[-2:], ["auth refactor", "wants permission"])
        for option in (["--urgency", "normal"], ["--expire-time", "0"], ["--hint", "boolean:suppress-sound:true"],
                       ["--action", "default=Open"], ["--app-name", "Claude Code"]):
            self.assertIn(option, [args[i:i + 2] for i in range(len(args) - 1)])
        self.assertIn("--print-id", args)
        self.assertNotIn("rm -rf", json.dumps(self.called()))
        self.assertNotIn("clean up", json.dumps(self.called()))
        self.assertEqual(self.note()["notified"]["kind"], "waiting")

    def test_a_question_and_a_plan_say_only_what_they_are(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PreToolUse", **ASK)
        self.sends(1)
        self.event("PostToolUse", **ASK)
        self.event("PreToolUse", **PLAN)
        self.sends(2)
        self.assertEqual([args[-2:] for args in self.sent()], [["alpha", "asks a question"], ["alpha", "has a plan to approve"]])
        self.assertNotIn("secret", json.dumps(self.called()))
        self.assertNotIn("private key", json.dumps(self.called()))

    def test_a_wait_that_goes_on_sends_nothing_more(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.event("PermissionRequest", **READ_HOSTS)
        self.event("PreToolUse", agent_id="sub1", **READ_HOSTS)
        self.sends(1)

    def test_a_subagents_permission_request_is_a_wait_too(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", agent_id="sub1", **BASH_RM)
        self.sends(1)

    # --- it is withdrawn when it is no longer true

    def test_the_answer_withdraws_the_wait_and_its_helper_ends(self):
        for answer, fields in (("PostToolUse", BASH_RM), ("PermissionDenied", BASH_RM), ("PostToolBatch", {}),
                               ("Stop", {}), ("UserPromptSubmit", {"prompt": "never mind"})):
            with self.subTest(answer):
                self.calls.write_text("")
                self.event("UserPromptSubmit", prompt="go")
                self.event("PermissionRequest", **BASH_RM)
                self.sends(1)
                helper = self.note()["notified"]["pid"]
                self.event(answer, **fields)
                self.gone(helper)
                self.assertNotIn("notified", self.note())
                shown = self.sent()
                self.assertEqual(len(shown), 1)
                self.assertTrue(any(call[0] == "gdbus" and "CloseNotification" in " ".join(call) for call in self.called()))
                self.assertEqual(len(self.closed()), 1)

    def test_the_end_of_a_session_withdraws_either_kind(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PreToolUse", **ASK)
        self.sends(1)
        helper = self.note()["notified"]["pid"]
        self.event("SessionEnd", reason="exit")
        self.gone(helper)
        self.assertEqual(self.note(), {"ended": True, "at": self.note()["at"]})
        self.assertEqual(len(self.closed()), 1)

    def test_a_session_that_starts_anew_withdraws_it_and_a_compaction_does_not(self):
        for sent, source in enumerate(("startup", "resume", "clear"), 1):
            with self.subTest(source=source):
                self.event("UserPromptSubmit", prompt="go")
                self.event("PermissionRequest", **BASH_RM)
                self.sends(sent)                    # shown, so that withdrawing it has something to close
                helper = self.note()["notified"]["pid"]
                before = len(self.closed())
                self.event("SessionStart", source=source)
                self.gone(helper)
                self.assertNotIn("notified", self.note())
                self.assertEqual(len(self.closed()), before + 1)
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.sends(4)
        helper = self.note()["notified"]["pid"]
        before = len(self.closed())
        self.event("SessionStart", source="compact")
        time.sleep(0.5)
        self.assertEqual(self.note()["notified"]["pid"], helper)
        self.assertTrue(Path(f"/proc/{helper}").exists())
        self.assertEqual(len(self.closed()), before)

    def test_a_new_one_takes_the_place_of_the_old_one(self):
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        first = self.note()["notified"]["pid"]
        self.long_turn(6)
        self.event("Stop", last_assistant_message="Done.")
        self.sends(2)
        self.gone(first)
        self.assertEqual(self.note()["notified"]["kind"], "finished")
        self.wait_for(lambda: len(self.closed()) == 1, "the first to close")
        self.assertEqual(self.sent()[1][-1], "finished after 6 min")

    # --- the finished one

    def test_a_long_turn_says_it_finished_and_a_short_one_says_nothing(self):
        self.event("UserPromptSubmit", prompt="go")
        self.long_turn(4.9)
        self.event("Stop", last_assistant_message="Done.")
        self.event("UserPromptSubmit", prompt="go on")
        self.long_turn(65)
        self.event("Stop", last_assistant_message="Done again.")
        self.sends(1)
        self.assertEqual(self.sent()[0][-2:], ["alpha", "finished after 1 h 5 min"])
        self.assertNotIn("Done", json.dumps(self.called()))
        self.event("UserPromptSubmit", prompt="<task-notification>\n<task-id>t1</task-id>\n</task-notification>")
        time.sleep(0.3)
        self.assertEqual(self.closed(), [])           # a report is no prompt of yours
        helper = self.note()["notified"]["pid"]
        self.event("UserPromptSubmit", prompt="thanks")
        self.gone(helper)
        self.assertEqual(len(self.closed()), 1)

    def test_a_turn_that_failed_says_so(self):
        self.event("UserPromptSubmit", prompt="go")
        self.long_turn(8)
        self.event("StopFailure", error="rate limited")
        self.sends(1)
        self.assertEqual(self.sent()[0][-1], "stopped on an error after 8 min")

    def test_a_turn_a_background_task_began_and_a_subagents_end_never_count(self):
        self.event("UserPromptSubmit", prompt="<task-notification>\n<task-id>t1</task-id>\n</task-notification>")
        self.long_turn(30)
        self.event("Stop", last_assistant_message="Reported.")
        self.event("UserPromptSubmit", prompt="go")
        self.long_turn(30)
        self.event("SubagentStop", agent_id="sub1")
        self.event("Stop", agent_id="sub1")
        time.sleep(0.5)
        self.assertEqual(self.sent(), [])

    def test_the_threshold_and_the_choice_of_kinds_are_tokens(self):
        for tokens, wants_waiting, wants_finished in (({"finished_after": 1}, True, True), ({"finished_after": 0}, True, False),
                                                      ({"notify": False}, False, False), ({"notify": "waiting"}, True, False),
                                                      ({"notify": "finished", "finished_after": 1}, False, True), ({"finished_after": "x"}, True, False)):
            with self.subTest(tokens):
                self.calls.write_text("")
                theme(self.tmp, **tokens)
                self.event("UserPromptSubmit", prompt="go")
                self.event("PermissionRequest", **BASH_RM)
                self.sends(int(wants_waiting))
                self.event("PostToolUse", **BASH_RM)
                self.long_turn(2)
                self.event("Stop", last_assistant_message="Done.")
                self.sends(int(wants_waiting) + int(wants_finished))
                self.assertEqual([args[-1] for args in self.sent()],
                                 ["wants permission"] * wants_waiting + ["finished after 2 min"] * wants_finished)
                self.event("SessionEnd", reason="exit")

    # --- the window

    def with_sway(self, focus, learned=True):
        """sway with two windows: 42, where the prompt was sent from, and 7; then focus has focus."""
        for now in (42, focus):
            (self.tmp / "tree.json").write_text(json.dumps(sway_tree((42, "foot", 900001), (7, "firefox", 900002), focus=now)))
            self.env.update(SWAYSOCK=str(self.tmp / "sway.sock"), TREE=str(self.tmp / "tree.json"), FOCUS=str(now))
            if now == 42:
                self.event("UserPromptSubmit", prompt="go")
        if not learned:
            note = self.note()
            note.pop("window", None)
            (self.notes / "s1.json").write_text(json.dumps(note))

    def test_nothing_is_sent_while_the_sessions_window_has_focus(self):
        self.with_sway(focus=42)
        self.event("PermissionRequest", **BASH_RM)
        self.wait_for(lambda: any(call[:3] == ["swaymsg", "-t", "get_seats"] for call in self.called()), "the look at focus")
        helper = self.note()["notified"]["pid"]
        self.gone(helper)
        self.assertEqual(self.sent(), [])
        self.env["FOCUS"] = "7"
        self.event("PostToolUse", **BASH_RM)
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)

    def test_a_click_focuses_the_sessions_window(self):
        self.with_sway(focus=7)
        self.env["NOTIFY"] = "click"
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        helper = self.note()["notified"]["pid"]
        self.gone(helper)
        self.assertIn(["swaymsg", "[con_id=42]", "focus"], self.called())

    def test_a_click_with_no_window_known_focuses_nothing(self):
        self.with_sway(focus=7, learned=False)
        self.env["NOTIFY"] = "click"
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        self.gone(self.note()["notified"]["pid"])
        self.assertFalse([call for call in self.called() if call[0] == "swaymsg" and call[-1] == "focus"])

    # --- whatever is missing, the hook is quick and nothing is left running

    def missing(self, *names):
        for name in names:
            (self.bin / name).unlink()

    def test_without_notify_send_nothing_is_sent_and_the_note_is_kept(self):
        self.missing("notify-send")
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.gone(self.note()["notified"]["pid"])
        self.assertEqual(self.note()["wants"], "Bash: rm -rf build")

    def test_without_gdbus_busctl_closes_it_and_without_either_notify_send_is_interrupted(self):
        for gone, closer in ((("gdbus",), "busctl"), (("gdbus", "busctl"), "interrupted")):
            with self.subTest(closer):
                self.calls.write_text("")
                self.missing(*(name for name in gone if (self.bin / name).exists()))
                self.event("UserPromptSubmit", prompt="go")
                self.event("PermissionRequest", **BASH_RM)
                self.sends(1)
                helper = self.note()["notified"]["pid"]
                self.event("PostToolUse", **BASH_RM)
                self.gone(helper)
                self.assertIn(closer, [call[0] for call in self.called()])

    def test_without_sway_it_is_sent_and_a_click_only_closes_it(self):
        self.missing("swaymsg")
        self.env.update(NOTIFY="click", SWAYSOCK=str(self.tmp / "sway.sock"))
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        self.gone(self.note()["notified"]["pid"])

    def test_without_a_session_bus_the_helper_ends(self):
        self.env["NOTIFY"] = "fail"
        self.event("UserPromptSubmit", prompt="go")
        self.event("PermissionRequest", **BASH_RM)
        self.sends(1)
        self.gone(self.note()["notified"]["pid"])

    def test_a_service_that_never_answers_holds_up_neither_the_hook_nor_the_session_for_long(self):
        self.env["NOTIFY"] = "silent"
        self.event("UserPromptSubmit", prompt="go")
        took = self.event("PermissionRequest", **BASH_RM)
        self.assertLess(took, 3)
        helper = self.note()["notified"]["pid"]
        self.event("SessionEnd", reason="exit")         # withdrawn before it was ever up
        self.gone(helper, seconds=20)

    def test_a_helper_that_is_no_longer_there_is_not_mistaken_for_another_process(self):
        sleeper = subprocess.Popen(["/bin/sleep", "30"])
        self.addCleanup(sleeper.wait)
        self.addCleanup(sleeper.kill)
        self.event("UserPromptSubmit", prompt="go")
        note = self.note()
        note["notified"] = {"pid": sleeper.pid, "kind": "finished"}
        (self.notes / "s1.json").write_text(json.dumps(note))
        self.event("UserPromptSubmit", prompt="again")
        time.sleep(0.3)
        self.assertIsNone(sleeper.poll())
        self.assertNotIn("notified", self.note())

    def test_only_this_sessions_own_helper_is_ended(self):
        # Stand-ins that look like helpers by their command lines: another session's, then this one's.
        script = self.tmp / "other" / "lcars-agent-notify"
        script.parent.mkdir()
        script.write_text("import time\ntime.sleep(30)\n")
        for session, survives in (("s2", True), ("s1", False)):
            with self.subTest(session=session):
                stand_in = subprocess.Popen([sys.executable, "-I", str(script), session])
                self.addCleanup(stand_in.wait)
                self.addCleanup(stand_in.kill)
                self.event("UserPromptSubmit", prompt="go")
                note = self.note()
                note["notified"] = {"pid": stand_in.pid, "kind": "finished"}
                (self.notes / "s1.json").write_text(json.dumps(note))
                self.event("UserPromptSubmit", prompt="again")
                time.sleep(0.5)
                self.assertEqual(stand_in.poll() is None, survives)
                self.assertNotIn("notified", self.note())


class NotifyHelper(unittest.TestCase):
    """bin/lcars-agent-notify on its own."""

    def test_it_stops_waiting_for_a_notification_that_is_never_shown(self):
        loader = SourceFileLoader("lcars_agent_notify", str(HOOK.with_name("lcars-agent-notify")))
        helper = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_agent_notify", loader))
        loader.exec_module(helper)
        quiet, kept = os.pipe()
        for fd in (quiet, kept):
            self.addCleanup(os.close, fd)
        began = time.monotonic()
        self.assertEqual(list(helper.lines(quiet, time.monotonic() + 0.3)), [])
        self.assertLess(time.monotonic() - began, 2)
        told, tell = os.pipe()
        self.addCleanup(os.close, told)
        os.write(tell, b"17\ndefault\n")
        os.close(tell)
        self.assertEqual(list(helper.lines(told, time.monotonic() + 0.3)), ["17", "default"])

    def test_a_session_whose_process_has_gone_is_noticed_between_lines(self):
        loader = SourceFileLoader("lcars_agent_notify", str(HOOK.with_name("lcars-agent-notify")))
        helper = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_agent_notify", loader))
        loader.exec_module(helper)
        session = subprocess.Popen(["/bin/sleep", "30"])
        self.addCleanup(session.wait)
        self.addCleanup(session.kill)
        # A shell started only to run the hook is passed over: by its command line, or by its age.
        wrapper = subprocess.Popen(["/bin/sh", "-c", "sleep 30; : lcars-agent-hook"])     # two commands: no exec
        self.addCleanup(wrapper.wait)
        self.addCleanup(wrapper.kill)
        time.sleep(0.2)
        self.assertEqual(helper.session_process([wrapper.pid]), (0, 0.0))
        self.assertEqual(helper.session_process([999999999, session.pid]), (0, 0.0))    # younger than this test
        helper.YOUNG = float("-inf")    # age no longer counts: only the command line does
        watched = helper.session_process([999999999, wrapper.pid, session.pid])
        self.assertEqual(watched, (session.pid, helper.started(session.pid)))
        self.assertGreater(watched[1], 0)
        self.assertFalse(helper.session_gone(watched))
        session.kill()
        session.wait()
        self.assertTrue(helper.session_gone(watched))
        self.assertTrue(helper.session_gone((os.getpid(), 1.0)))        # the number is another process's now
        self.assertFalse(helper.session_gone((0, 0.0)))                 # nothing to watch: never gone
        told, tell = os.pipe()
        for fd in (told, tell):
            self.addCleanup(os.close, fd)
        os.write(tell, b"17\n")
        ticks = []

        def idle():
            ticks.append(1)
            if len(ticks) == 2:
                raise helper.Withdrawn

        seen = []
        with self.assertRaises(helper.Withdrawn):
            for line in helper.lines(told, time.monotonic() + 1, idle, 0.1):
                seen.append(line)
        self.assertEqual((seen, len(ticks)), (["17"], 2))

    def test_a_wrong_argument_is_a_usage_error(self):
        run = subprocess.run([sys.executable, "-I", str(HOOK.with_name("lcars-agent-notify")), "s1"], capture_output=True,
                             text=True, timeout=30, env={"PATH": "/nonexistent"})
        self.assertEqual(run.returncode, 2)
        self.assertIn("Usage: lcars-agent-notify", run.stderr)


if __name__ == "__main__":
    unittest.main()
