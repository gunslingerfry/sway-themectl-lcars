"""Agents helper tests: lcars/bin/lcars-agents against a stand-in for the claude command.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

The stand-in prints a fixed list for each configuration directory and records which directory
each call was for. No real Claude Code is asked, and nothing outside a temporary home is touched.
How a session's window is found is tried on canned sway trees and a made-up /proc, and once
through the script with a stand-in swaymsg.
"""

import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-agents"
SWAYMSG = """#!/bin/sh
cat "$TREE"
"""

# Prints $FIXTURES/default.json with CLAUDE_CONFIG_DIR unset, else the file named after that
# directory's last part, and adds the directory, or "<unset>", to $CALLS.
CLAUDE = """#!/bin/sh
echo "${CLAUDE_CONFIG_DIR:-<unset>} $*" >> "$CALLS"
if [ -z "${CLAUDE_CONFIG_DIR:-}" ]; then
    cat "$FIXTURES/default.json"
else
    cat "$FIXTURES/${CLAUDE_CONFIG_DIR##*/}.json"
fi
"""

DEFAULT = [
    {"pid": 11, "cwd": "/work/alpha", "kind": "interactive", "startedAt": 300, "sessionId": "a", "name": "alpha-1", "status": "idle"},
    {"pid": 12, "cwd": "/work/bravo", "kind": "interactive", "startedAt": 200, "sessionId": "b", "name": "bravo-1", "status": "busy"},
    {"id": "c", "cwd": "/work/charlie", "kind": "background", "startedAt": 100, "sessionId": "c", "name": "charlie job", "state": "blocked"},
]
OTHER = [
    {"pid": 21, "cwd": "/home/x/delta", "kind": "interactive", "startedAt": 50, "sessionId": "d", "name": "delta-1",
     "status": "waiting", "waitingFor": "permission prompt"},
]


def load_script():
    """The script as a module, for its functions."""
    loader = SourceFileLoader("lcars_agents", str(SCRIPT))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_agents", loader))
    loader.exec_module(module)
    return module


def sway_tree(*windows):
    """A sway tree, cut down to what matters, holding windows given as (container id, app id, pid)."""
    views = [{"id": con, "type": "con", "pid": pid, "app_id": app, "nodes": [], "floating_nodes": []} for con, app, pid in windows]
    workspace = {"id": 3, "type": "workspace", "nodes": views[1:], "floating_nodes": views[:1]}
    scratch = {"id": 4, "type": "workspace", "name": "__i3_scratch", "nodes": [], "floating_nodes": []}
    return {"id": 1, "type": "root", "nodes": [{"id": 2, "type": "output", "nodes": [workspace, scratch]}]}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LcarsAgents(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-agents-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.home = self.tmp / "home"
        self.bin = self.tmp / "bin"
        self.fixtures = self.tmp / "fixtures"
        self.other = self.home / "other-config"
        for directory in (self.home / ".claude", self.bin, self.fixtures, self.other):
            directory.mkdir(parents=True)
        (self.other / ".claude.json").write_text("{}\n")
        (self.fixtures / "default.json").write_text(json.dumps(DEFAULT))
        (self.fixtures / "other-config.json").write_text(json.dumps(OTHER))
        claude = self.bin / "claude"
        claude.write_text(CLAUDE)
        claude.chmod(0o755)
        self.calls = self.tmp / "calls"

    def run_script(self, *args, path=None, **env):
        """Run the helper. Returns (exit status, its list or None, stderr, the directories asked)."""
        run = subprocess.run(
            [sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, timeout=30,
            env={"PATH": path if path is not None else f"{self.bin}:/usr/bin:/bin", "HOME": str(self.home),
                 "CALLS": str(self.calls), "FIXTURES": str(self.fixtures), **env})
        try:
            listed = json.loads(run.stdout)
        except ValueError:
            listed = None
        asked = [line.split(" ")[0] for line in self.calls.read_text().splitlines()] if self.calls.exists() else []
        return run.returncode, listed, run.stderr, asked

    def test_the_default_directory_alone(self):
        status, listed, _, asked = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(asked, ["<unset>"])
        self.assertEqual([item["name"] for item in listed], ["charlie job", "bravo-1", "alpha-1"])
        self.assertEqual([item["state"] for item in listed], ["waiting", "working", "idle"])
        self.assertEqual(listed[1], {"name": "bravo-1", "project": "bravo", "cwd": "/work/bravo", "kind": "interactive",
                                     "branch": "", "state": "working", "waits": "", "dir": "~/.claude", "started": 200,
                                     "pid": 12, "asked": "", "doing": "", "wants": "", "asks": "", "last": "",
                                     "title": "", "mode": "", "model": "", "began": 0, "waited": 0, "rested": 0,
                                     "compacting": 0, "took": 0, "tools": 0, "failed": 0, "tasks": 0, "woken": 0,
                                     "agents": 0, "agent_types": "", "task_types": "", "window": 0, "via": "",
                                     "dirs_asked": ["~/.claude"]})

    def test_what_the_hook_noted_of_a_session_is_added_to_it(self):
        notes = self.tmp / "notes"
        notes.mkdir()
        (notes / "b.json").write_text(json.dumps({
            "asked": "fix the build" + "!" * 400, "last": "one\ntwo\n" + "z" * 2000,
            "doing": "Bash: make", "wants": 7, "at": 1, "began": 9, "tools": 3, "tasks": "odd",
            "mode": "plan", "extra": "x", "woken": True, "subs": {"a1": "Explore", "a2": "reviewer", "a3": "Explore", "a4": 5},
            "kinds": ["shell", "workflow", "shell", None]}))
        (notes / "a.json").write_text("not json")
        (notes / "c.json").write_text(json.dumps({"ended": True, "at": 5, "asked": "left over"}))
        _, listed, _, _ = self.run_script(LCARS_AGENTS_DIR=str(notes))
        bravo = next(item for item in listed if item["name"] == "bravo-1")
        self.assertEqual((bravo["asked"][:14], len(bravo["asked"]), bravo["doing"], bravo["wants"], bravo["mode"]),
                         ("fix the build!", 240, "Bash: make", "", "plan"))
        self.assertEqual((bravo["last"][:8], len(bravo["last"])), ("one\ntwo\n", 1200))     # several lines, so longer
        self.assertEqual((bravo["began"], bravo["tools"], bravo["tasks"], bravo["rested"], bravo["woken"]), (9, 3, 0, 0, 1))
        self.assertEqual((bravo["agents"], bravo["agent_types"], bravo["task_types"]),
                         (4, "Explore ×2, reviewer", "shell ×2, workflow"))
        self.assertNotIn("extra", bravo)
        self.assertNotIn("at", bravo)
        alpha = next(item for item in listed if item["name"] == "alpha-1")
        self.assertEqual((alpha["asked"], alpha["doing"], alpha["began"], alpha["agents"]), ("", "", 0, 0))
        charlie = next(item for item in listed if item["name"] == "charlie job")
        self.assertEqual((charlie["asked"], charlie["began"]), ("", 0))     # an ended session's file says nothing

    def test_a_compaction_is_believed_for_a_while_and_never_of_a_session_that_waits(self):
        import time
        now = int(time.time() * 1000)
        notes = self.tmp / "notes"
        notes.mkdir()
        (notes / "a.json").write_text(json.dumps({"compacting": now - 20_000}))            # alpha: idle
        (notes / "b.json").write_text(json.dumps({"compacting": now - 3_600_000}))         # bravo: working, an hour on
        (notes / "c.json").write_text(json.dumps({"compacting": now - 20_000}))            # charlie: waiting
        _, listed, _, _ = self.run_script(LCARS_AGENTS_DIR=str(notes))
        told = {item["name"]: item["compacting"] > 0 for item in listed}
        self.assertEqual(told, {"alpha-1": True, "bravo-1": False, "charlie job": False})

    def test_the_branch_of_a_sessions_directory_is_told(self):
        repo = self.tmp / "repo"
        repo.mkdir()
        git = {"PATH": "/usr/bin:/bin", "HOME": str(self.home), "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}
        subprocess.run(["git", "init", "-q", "-b", "feature/x", str(repo)], check=True, env=git)
        subprocess.run(["git", "-C", str(repo), "-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-q",
                        "--allow-empty", "-m", "x"], check=True, env=git)
        subprocess.run(["git", "-C", str(repo), "tag", "feature/x"], check=True, env=git)     # a tag of the same name
        (self.fixtures / "default.json").write_text(json.dumps([
            {"pid": 1, "cwd": str(repo), "kind": "interactive", "startedAt": 2, "name": "in a repo", "status": "idle"},
            {"pid": 2, "cwd": str(self.tmp), "kind": "interactive", "startedAt": 1, "name": "outside one", "status": "idle"},
            {"pid": 3, "cwd": "relative/path", "kind": "interactive", "startedAt": 0, "name": "odd", "status": "idle"},
        ]))
        _, listed, _, _ = self.run_script(GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_SYSTEM="/dev/null", GIT_CEILING_DIRECTORIES=str(self.tmp))
        self.assertEqual({item["name"]: item["branch"] for item in listed}, {"in a repo": "feature/x", "outside one": "", "odd": ""})

    def test_it_asks_with_the_documented_command(self):
        self.run_script()
        self.assertEqual(self.calls.read_text().strip(), "<unset> agents --json")

    def test_a_named_directory_is_asked_too_and_listed_after_the_default_one(self):
        status, listed, _, asked = self.run_script(str(self.other))
        self.assertEqual(status, 0)
        self.assertEqual(asked, ["<unset>", str(self.other)])
        self.assertEqual([item["name"] for item in listed], ["charlie job", "bravo-1", "alpha-1", "delta-1"])
        self.assertEqual([item["dir"] for item in listed], ["~/.claude"] * 3 + ["~/other-config"])
        self.assertEqual(listed[3]["waits"], "permission prompt")
        self.assertEqual(listed[3]["cwd"], "/home/x/delta")

    def test_every_item_tells_the_directories_asked_not_those_refused_or_without_sessions(self):
        _, listed, _, _ = self.run_script()
        self.assertEqual({tuple(item["dirs_asked"]) for item in listed}, {("~/.claude",)})
        empty = self.home / "typo"
        empty.mkdir()
        _, listed, _, _ = self.run_script(str(self.other), str(empty), str(self.other))
        self.assertEqual({tuple(item["dirs_asked"]) for item in listed}, {("~/.claude", "~/other-config")})
        (self.fixtures / "other-config.json").write_text("[]")
        _, listed, _, _ = self.run_script(str(self.other))
        self.assertEqual({tuple(item["dirs_asked"]) for item in listed}, {("~/.claude", "~/other-config")})
        self.assertNotIn("~/other-config", {item["dir"] for item in listed})

    def test_a_background_sessions_state_counts_for_more_than_its_process(self):
        (self.fixtures / "default.json").write_text(json.dumps([
            {"id": "w", "cwd": "/w", "kind": "background", "startedAt": 2, "name": "sleeping loop", "state": "working", "status": "idle"},
            {"id": "b", "cwd": "/b", "kind": "background", "startedAt": 1, "name": "needs login", "state": "blocked", "status": "idle"},
        ]))
        _, listed, _, _ = self.run_script()
        self.assertEqual([(item["name"], item["state"]) for item in listed], [("needs login", "waiting"), ("sleeping loop", "working")])

    def test_a_session_with_fields_of_the_wrong_kind_does_not_lose_the_rest(self):
        (self.fixtures / "default.json").write_text(json.dumps([
            {"name": "odd one", "status": ["x"], "startedAt": "5", "cwd": 7, "pid": "12", "waitingFor": {"a": 1}},
            "not a session",
            {"name": "plain", "status": "idle", "startedAt": 3, "cwd": "/p", "pid": 9},
        ]))
        status, listed, _, _ = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual([item["name"] for item in listed], ["odd one", "plain"])
        self.assertEqual((listed[0]["started"], listed[0]["pid"], listed[0]["cwd"], listed[0]["waits"]), (0, 0, "", ""))

    def test_the_home_directory_a_blank_and_a_relative_name_are_never_asked(self):
        (self.home / ".claude.json").write_text("{}\n")       # the default configuration's own file
        status, listed, stderr, asked = self.run_script("~", str(self.home), "", ".", "other-config")
        self.assertEqual((status, asked), (0, ["<unset>"]))
        self.assertEqual(len(listed), 3)
        self.assertIn("home directory", stderr)
        self.assertIn("not an absolute path", stderr)

    def test_a_directory_with_no_configuration_in_it_is_not_asked(self):
        empty = self.home / "typo"
        empty.mkdir()
        status, listed, stderr, asked = self.run_script(str(empty), str(self.home / "missing"))
        self.assertEqual((status, asked), (0, ["<unset>"]))
        self.assertEqual(len(listed), 3)
        self.assertIn("not asked", stderr)
        self.assertFalse((empty / ".claude.json").exists())
        self.assertFalse((self.home / "missing").exists())

    def test_the_default_directory_is_never_passed_by_name(self):
        (self.home / ".claude" / ".claude.json").write_text("{}\n")     # even if such a file is there
        _, listed, _, asked = self.run_script(str(self.home / ".claude"), "~/.claude")
        self.assertEqual(asked, ["<unset>"])
        self.assertEqual(len(listed), 3)

    def test_a_directory_named_twice_is_asked_once(self):
        _, listed, _, asked = self.run_script(str(self.other), "~/other-config")
        self.assertEqual(asked, ["<unset>", str(self.other)])
        self.assertEqual(len(listed), 4)

    def test_the_callers_own_configuration_directory_does_not_leak_into_the_default_query(self):
        _, _, _, asked = self.run_script(CLAUDE_CONFIG_DIR=str(self.other))
        self.assertEqual(asked, ["<unset>"])

    def test_a_directory_whose_answer_is_not_a_list_is_left_out(self):
        (self.fixtures / "other-config.json").write_text("Claude configuration file not found\n")
        status, listed, stderr, _ = self.run_script(str(self.other))
        self.assertEqual(status, 0)
        self.assertEqual(len(listed), 3)
        self.assertIn(str(self.other), stderr)

    def test_without_claude_the_list_is_empty(self):
        empty = self.tmp / "no-programs"
        empty.mkdir()
        status, listed, _, asked = self.run_script(path=str(empty))
        self.assertEqual((status, listed, asked), (0, [], []))

    def test_an_option_is_a_usage_error(self):
        status, listed, stderr, asked = self.run_script("--all")
        self.assertEqual((status, listed, asked), (2, None, []))
        self.assertIn("Usage: lcars-agents", stderr)


class SessionWindow(unittest.TestCase):
    """resolve(): a session's window from the hook's note, sway's windows, and /proc."""

    @classmethod
    def setUpClass(cls):
        cls.script = load_script()

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-agents-proc-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        # A made-up process tree: the session 500 runs in a shell 400 under a terminal 300, which
        # was started from a shell 200 in another terminal 100. 600 runs under a tmux server 700.
        for pid, parent, name in ((100, 1, "foot"), (200, 100, "zsh"), (300, 200, "wezterm-gui"), (400, 300, "zsh"),
                                  (500, 400, "claude (main)"), (700, 1, "tmux: server"), (600, 700, "claude")):
            (self.tmp / str(pid)).mkdir()
            (self.tmp / str(pid) / "stat").write_text(f"{pid} ({name}) S {parent} {pid} {pid} 0 -1 4194560\n")

    def resolve(self, pid, learned, found):
        return self.script.resolve(pid, learned, found, proc=self.tmp)

    def windows(self, *given):
        return self.script.windows(sway_tree(*given))

    def test_a_learned_window_that_is_still_there_is_the_one(self):
        found = self.windows((40, "foot", 100), (41, "org.wezfurlong.wezterm", 300), (42, "org.wezfurlong.wezterm", 300))
        self.assertEqual(self.resolve(500, {"con": 42, "app": "org.wezfurlong.wezterm"}, found), (42, "learned"))
        self.assertEqual(self.resolve(600, {"con": 40, "app": "foot"}, found), (40, "learned"))    # under tmux too

    def test_a_learned_window_that_has_gone_is_not_the_one(self):
        found = self.windows((40, "foot", 100), (41, "org.wezfurlong.wezterm", 300))
        self.assertEqual(self.resolve(500, {"con": 42, "app": "org.wezfurlong.wezterm"}, found), (41, "ancestry"))
        self.assertEqual(self.resolve(600, {"con": 42, "app": "org.wezfurlong.wezterm"}, found), (0, ""))

    def test_a_learned_window_that_is_another_program_now_is_not_the_one(self):
        found = self.windows((42, "firefox", 900), (40, "foot", 100))
        self.assertEqual(self.resolve(600, {"con": 42, "app": "org.wezfurlong.wezterm"}, found), (0, ""))
        first = self.windows((1, "firefox", 900), (40, "foot", 100))       # True must not pass for container 1
        self.assertEqual(self.resolve(600, {"con": True, "app": "firefox"}, first), (0, ""))

    def test_the_one_window_of_the_nearest_forebear_that_has_any(self):
        found = self.windows((40, "foot", 100), (41, "org.wezfurlong.wezterm", 300), (50, "firefox", 900))
        self.assertEqual(self.resolve(500, {}, found), (41, "ancestry"))

    def test_two_windows_of_the_nearest_forebear_are_no_answer(self):
        found = self.windows((40, "foot", 100), (41, "org.wezfurlong.wezterm", 300), (42, "org.wezfurlong.wezterm", 300))
        self.assertEqual(self.resolve(500, {}, found), (0, ""))

    def test_no_window_among_the_forebears_is_no_answer(self):
        found = self.windows((40, "foot", 100), (50, "firefox", 900))
        self.assertEqual(self.resolve(600, {}, found), (0, ""))         # tmux's server is no window's
        self.assertEqual(self.resolve(0, {}, found), (0, ""))           # no pid
        self.assertEqual(self.resolve(12345, {}, found), (0, ""))       # a process that is gone

    def test_without_sway_there_is_no_window(self):
        self.assertEqual(self.resolve(500, {"con": 41, "app": "foot"}, None), (0, ""))
        self.assertEqual(self.resolve(500, {"con": 41, "app": "foot"}, []), (0, ""))

    def test_an_x11_window_is_told_by_its_class_and_a_workspace_is_no_window(self):
        tree = sway_tree((40, "foot", 100))
        tree["nodes"][0]["nodes"][0]["nodes"].append({"id": 43, "type": "con", "pid": 800, "app_id": None,
                                                      "window_properties": {"class": "XTerm"}, "nodes": []})
        self.assertEqual(sorted(self.script.windows(tree)), [(40, "foot", 100), (43, "XTerm", 800)])

    def test_the_script_reports_the_window_and_how_it_was_found(self):
        home = self.tmp / "home"
        (home / ".claude").mkdir(parents=True)
        bin_dir, notes = self.tmp / "bin", self.tmp / "notes"
        bin_dir.mkdir()
        notes.mkdir()
        for name, text in (("swaymsg", SWAYMSG), ("claude", "#!/bin/sh\ncat \"$FIXTURE\"\n")):
            (bin_dir / name).write_text(text)
            (bin_dir / name).chmod(0o755)
        me = os.getpid()                    # a real process, so that the real /proc has its parents
        (self.tmp / "list.json").write_text(json.dumps([
            {"pid": me, "sessionId": "a", "name": "learned", "kind": "interactive", "status": "idle", "startedAt": 1},
            {"pid": me, "sessionId": "b", "name": "by its process", "kind": "interactive", "status": "idle", "startedAt": 2},
            {"pid": 0, "sessionId": "c", "name": "neither", "kind": "interactive", "status": "idle", "startedAt": 3}]))
        (notes / "a.json").write_text(json.dumps({"window": {"con": 77, "app": "foot"}}))
        (self.tmp / "tree.json").write_text(json.dumps(sway_tree((77, "foot", 900), (78, "kitty", me))))
        env = {"PATH": f"{bin_dir}:/usr/bin:/bin", "HOME": str(home), "LCARS_AGENTS_DIR": str(notes),
               "FIXTURE": str(self.tmp / "list.json"), "TREE": str(self.tmp / "tree.json")}

        def told(**more):
            run = subprocess.run([sys.executable, "-I", str(SCRIPT)], capture_output=True, text=True, timeout=30,
                                 env={**env, **more})
            return {item["name"]: (item["window"], item["via"]) for item in json.loads(run.stdout)}

        self.assertEqual(told(SWAYSOCK=str(self.tmp / "sway.sock")),
                         {"learned": (77, "learned"), "by its process": (78, "ancestry"), "neither": (0, "")})
        self.assertEqual(set(told().values()), {(0, "")})              # no sway in this session


if __name__ == "__main__":
    unittest.main()
