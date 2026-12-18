"""Run page tests: lcars/bin/lcars-run with made-up commands and stand-ins for notify-send and the
terminal, in a made-up home and runtime directory; and the page's rows (Run.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
No notification is sent and no terminal opens.
"""

import importlib.machinery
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
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-run"
RUN_JS = ROOT / "lcars" / "quickshell" / "lcars" / "Run.js"
NODE = shutil.which("node")

# Writes its arguments, one to a line, to $FAKE/notified.N, the Nth call's; prints "default", as
# for a click, while $FAKE/click is there.
NOTIFY = r"""#!/bin/sh
n=1
while [ -e "$FAKE/notified.$n" ]; do n=$((n + 1)); done
for arg in "$@"; do printf '%s\n' "$arg"; done > "$FAKE/notified.new.$$"
mv "$FAKE/notified.new.$$" "$FAKE/notified.$n"
[ -e "$FAKE/click" ] && printf 'default\n'
exit 0
"""

# The terminal: writes its arguments, one to a line, to $FAKE/term.
TERMINAL = r"""#!/bin/sh
for arg in "$@"; do printf '%s\n' "$arg"; done > "$FAKE/term.new"
mv "$FAKE/term.new" "$FAKE/term"
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def load_helper():
    loader = importlib.machinery.SourceFileLoader("lcars_run", str(SCRIPT))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_run", loader))
    loader.exec_module(module)
    return module


class LcarsRun(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-run-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.fake = self.tmp / "fake"
        self.home = self.tmp / "home"
        self.runtime = self.tmp / "runtime"
        for directory in (self.bin, self.fake, self.home, self.runtime):
            directory.mkdir()
        self.runtime.chmod(0o700)
        self.stand_in("notify-send", NOTIFY)
        self.stand_in("fake-term", TERMINAL)
        # A shell and the tools the stand-ins and the made-up commands use: PATH holds nothing else.
        for tool in ("sh", "mv", "sleep", "cat"):
            (self.bin / tool).symlink_to(shutil.which(tool))
        self.tokens()
        self.addCleanup(self.stop_all)

    def stand_in(self, name, text):
        program = self.bin / name
        program.write_text(text)
        program.chmod(0o755)

    def tokens(self, **run):
        generated = self.home / ".config/themes/active/generated"
        generated.mkdir(parents=True, exist_ok=True)
        (generated / "theme.json").write_text(json.dumps({
            "run": dict({"shell": ["sh", "-c"]}, **run),
            "terminal": {"float": "fake-term --title 'a run'"},
        }))

    def helper(self, *args, env=None):
        environment = {"PATH": str(self.bin), "FAKE": str(self.fake), "HOME": str(self.home),
                       "XDG_RUNTIME_DIR": str(self.runtime)}
        environment.update(env or {})
        return subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True,
                              env={k: v for k, v in environment.items() if v is not None}, timeout=60)

    def start(self, text):
        run = self.helper("start", "--", text)
        self.assertEqual(run.returncode, 0, run.stderr)
        return run.stdout.strip()

    def listed(self):
        run = self.helper("list")
        self.assertEqual(run.returncode, 0, run.stderr)
        return [json.loads(line) for line in run.stdout.splitlines()]

    def notified(self, count=1, wait=15):
        """The arguments of the first `count` notifications, once they are all there, each without the
        "--" that stands before its words; fails after `wait` s."""
        for _ in range(wait * 10):
            if all((self.fake / ("notified.%d" % n)).exists() for n in range(1, count + 1)):
                told = [(self.fake / ("notified.%d" % n)).read_text().split("\n")[:-1] for n in range(1, count + 1)]
                for args in told:
                    self.assertIn("--", args)
                    args.remove("--")
                return told
            time.sleep(0.1)
        self.fail("%d notifications did not come" % count)

    def settled(self):
        """Waits until no run is going, so the history and the runtime directory are final."""
        for _ in range(150):
            if not any(row["running"] for row in self.listed()):
                time.sleep(0.3)
                return
            time.sleep(0.1)
        self.fail("a run never ended")

    def stop_all(self):
        base = self.runtime / "lcars-run"
        for record in base.glob("*/run.json") if base.exists() else []:
            pid = json.loads(record.read_text()).get("pid")
            try:
                os.killpg(os.getpgid(pid), 9)
            except (OSError, TypeError):
                pass

    def test_a_run_that_ends_well_says_done_with_its_command_and_last_four_lines(self):
        run_id = self.start("printf 'one\\ntwo\\n\\n  \\nthree\\nfour <b>&\\nfive\\n'")
        self.assertRegex(run_id, r"^[0-9a-f]+-[0-9a-f]{6}$")
        told = self.notified()[0]
        self.assertEqual(told[:8], ["-a", "Run", "-u", "normal", "-h", "boolean:suppress-sound:true",
                                    "-A", "default=Open"])
        self.assertEqual(told[8], "DONE · printf 'one\\ntwo\\n\\n \\nthree\\nfour <b>&\\nfive\\n'")
        self.assertEqual(told[9:], ["two", "three", "four &lt;b&gt;&amp;", "five"])

    def test_a_run_that_fails_says_its_exit_status(self):
        self.start("echo broke; exit 3")
        told = self.notified()[0]
        self.assertEqual(told[8], "FAILED (EXIT 3) · echo broke; exit 3")
        self.assertEqual(told[9:], ["broke"])

    def test_a_run_with_no_output_says_so(self):
        self.start("true")
        self.assertEqual(self.notified()[0][9:], ["(no output)"])

    def test_a_run_past_the_limit_is_stopped_with_everything_it_started(self):
        self.tokens(limit=1)
        began = time.monotonic()
        self.start("echo begun; sleep 30 & sleep 30")
        told = self.notified()[0]
        self.assertLess(time.monotonic() - began, 10)
        self.assertEqual(told[8], "STOPPED AFTER 1 S · echo begun; sleep 30 & sleep 30")
        self.assertEqual(told[9:], ["begun"])

    def test_an_interactive_shell_past_the_limit_is_stopped_before_the_kill(self):
        self.tokens(shell=["sh", "-i", "-c"], limit=1)
        began = time.monotonic()
        self.start("while :; do echo tick; sleep 1; done")
        self.assertTrue(self.notified()[0][8].startswith("STOPPED AFTER 1 S · "))
        self.assertLess(time.monotonic() - began, 8)

    def test_the_command_runs_in_a_session_of_its_own_and_outlives_its_starter(self):
        run_id = self.start('read -r line < /proc/$$/stat; set -- $line; echo "$6"; sleep 1; echo after')
        self.notified()
        output = (self.runtime / "lcars-run" / run_id / "output").read_text().split()
        self.assertNotEqual(int(output[0]), os.getsid(0))
        self.assertEqual(output[1], "after")

    def test_the_output_and_the_history_are_for_their_owner_alone(self):
        run_id = self.start("echo made-up-$((6 * 7))")
        self.notified()
        self.settled()
        folder = self.runtime / "lcars-run" / run_id
        state = self.home / ".local/state/lcars"
        for path, mode in ((self.runtime / "lcars-run", 0o700), (folder, 0o700), (folder / "output", 0o600),
                           (state, 0o700), (state / "run-history.json", 0o600)):
            with self.subTest(path=path.name):
                self.assertEqual(stat.S_IMODE(path.stat().st_mode), mode)
        self.assertEqual((folder / "output").read_text(), "made-up-42\n")
        self.assertNotIn("made-up-42", (state / "run-history.json").read_text())

    def test_the_history_keeps_the_newest_commands_once_and_as_many_outputs(self):
        self.tokens(history=2)
        for n, text in enumerate(["echo a", "echo b", "echo a", "echo c"], start=1):
            self.start(text)
            self.notified(n)
            self.settled()
        rows = self.listed()
        self.assertEqual([(r["command"], r["running"], r["exit"]) for r in rows],
                         [("echo c", False, 0), ("echo a", False, 0)])
        self.assertEqual(len(list((self.runtime / "lcars-run").glob("*/output"))), 2)

    def test_no_history_keeps_no_command_and_no_output(self):
        self.tokens(history=0)
        self.start("echo gone")
        self.notified()
        self.settled()
        time.sleep(0.5)
        self.assertEqual(self.listed(), [])
        self.assertFalse((self.home / ".local/state/lcars/run-history.json").exists())
        self.assertEqual(list((self.runtime / "lcars-run").glob("*/output")), [])

    def test_a_command_with_a_space_in_front_is_private(self):
        self.start(" echo made-up-secret; sleep 2")
        rows = self.listed()
        self.assertEqual([(r["private"], r["running"], "command" in r) for r in rows], [(True, True, False)])
        told = self.notified()[0]
        self.assertEqual(told[8:], ["-e", "DONE"])
        self.settled()
        self.assertEqual(self.listed(), [])
        self.assertFalse((self.home / ".local/state/lcars/run-history.json").exists())

    def test_two_runs_at_once_are_listed_newest_first_and_both_told(self):
        self.tokens(history=5)
        self.start("sleep 2; echo first")
        self.start("sleep 2; echo second")
        rows = self.listed()
        self.assertEqual([(r["command"], r["running"]) for r in rows],
                         [("sleep 2; echo second", True), ("sleep 2; echo first", True)])
        self.assertTrue(all(isinstance(r["took"], int) for r in rows))
        bodies = sorted(told[9] for told in self.notified(2))
        self.assertEqual(bodies, ["first", "second"])
        self.settled()
        self.assertEqual([(r["command"], r["running"]) for r in self.listed()][0][1], False)

    def test_a_notification_whose_words_begin_with_a_dash_is_still_sent(self):
        helper = load_helper()
        (self.bin / "notify-send").write_text("#!/bin/sh\n" 'for arg in "$@"; do [ "$seen" = 1 ] || case $arg in --) seen=1; continue ;; esac; '
                                              '[ "$seen" = 1 ] && printf "%s\\n" "$arg" >> "$FAKE/words"; done\n'
                                              '[ "$seen" = 1 ] || exit 1\n')
        (self.bin / "notify-send").chmod(0o755)
        os.environ.update(PATH=f"{self.bin}{os.pathsep}{os.environ['PATH']}", FAKE=str(self.fake))
        self.addCleanup(os.environ.pop, "FAKE", None)
        helper.NOTIFY_RETRY = 0
        self.assertEqual(helper.tell("-rf done", "--help\n-x", private=False), "")
        self.assertEqual((self.fake / "words").read_text(), "-rf done\n--help\n-x\n")

    def test_the_end_of_a_run_is_told_again_until_a_notification_server_takes_it(self):
        helper = load_helper()
        (self.bin / "notify-send").write_text("#!/bin/sh\n" 'n=$(cat "$FAKE/tries" 2>/dev/null || echo 0); echo $((n + 1)) > "$FAKE/tries"\n'
                                              '[ "$n" -ge 2 ] || exit 1\nprintf "default\\n"\n')
        (self.bin / "notify-send").chmod(0o755)
        os.environ.update(PATH=f"{self.bin}{os.pathsep}{os.environ['PATH']}", FAKE=str(self.fake))
        self.addCleanup(os.environ.pop, "FAKE", None)
        helper.NOTIFY_PAUSE = 0.05
        self.assertEqual(helper.tell("DONE", "ok", private=False), "default")
        self.assertEqual((self.fake / "tries").read_text().strip(), "3")
        (self.fake / "tries").write_text("-1000")
        helper.NOTIFY_RETRY = 0.2
        self.assertEqual(helper.tell("DONE", "ok", private=False), "")       # it gives up in the end

    def test_a_click_opens_the_whole_output_in_the_terminal(self):
        (self.fake / "click").touch()
        run_id = self.start("echo 1; echo 2; echo 3; echo 4; echo 5")
        self.notified()
        for _ in range(100):
            if (self.fake / "term").exists():
                break
            time.sleep(0.1)
        output = self.runtime / "lcars-run" / run_id / "output"
        self.assertEqual((self.fake / "term").read_text().splitlines(),
                         ["--title", "a run", "less", "-R", "-+F", "+G", str(output)])
        self.assertEqual(output.read_text(), "1\n2\n3\n4\n5\n")

    def test_a_less_that_knows_the_mouse_wheel_is_told_to_scroll_by_it(self):
        for said, words in (("less 710 (PCRE2 regular expressions)", ["--mouse", "--wheel-lines=3"]), ("less 551", ["--mouse", "--wheel-lines=3"]),
                            ("less 550", []), ("less 487 (GNU regular expressions)", []), ("BusyBox v1.36.1 multi-call binary.", []), ("", [])):
            with self.subTest(said=said):
                self.stand_in("less", "#!/bin/sh\necho '%s'\n" % said)
                (self.fake / "term").unlink(missing_ok=True)
                run_id = self.start("echo 1")
                self.notified()
                self.assertEqual(self.helper("show", run_id).returncode, 0)
                for _ in range(100):
                    if (self.fake / "term").exists():
                        break
                    time.sleep(0.1)
                output = self.runtime / "lcars-run" / run_id / "output"
                self.assertEqual((self.fake / "term").read_text().splitlines()[2:], ["less", "-R", "-+F"] + words + ["+G", str(output)])

    def test_show_follows_a_run_that_is_still_going(self):
        run_id = self.start("echo early; sleep 3")
        self.assertEqual(self.helper("show", run_id).returncode, 0)
        for _ in range(50):
            if (self.fake / "term").exists():
                break
            time.sleep(0.1)
        self.assertEqual((self.fake / "term").read_text().splitlines()[2:6], ["less", "-R", "-+F", "+F"])

    def test_without_a_runtime_directory_nothing_runs(self):
        run = self.helper("start", "--", "echo never", env={"XDG_RUNTIME_DIR": None})
        self.assertEqual(run.returncode, 1)
        time.sleep(0.5)
        self.assertFalse((self.fake / "notified.1").exists())

    def test_a_wrong_argument_is_refused(self):
        for args in ([], ["start"], ["start", "--"], ["start", "  "], ["start", "a", "b"], ["show", "../x"],
                     ["list", "x"]):
            with self.subTest(args=args):
                self.assertEqual(self.helper(*args).returncode, 2)


class Rules(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.run_ = load_helper()

    def test_the_last_lines_are_as_a_terminal_leaves_them(self):
        raw = b"\x1b[1;32mgreen\x1b[0m\nhalf\rwhole\r\n\x1b]0;title\x07titled\n\tbell\x07\n" + b"x" * 200 + b"\n\n"
        lines = self.run_.last_lines(raw)
        self.assertEqual(lines[:3], ["whole", "titled", " bell"])
        self.assertEqual(len(lines[3]), self.run_.LINE_WIDTH)
        self.assertTrue(lines[3].endswith("…"))

    def test_what_bash_says_without_a_terminal_is_dropped_from_the_start_only(self):
        lead = self.run_.Lead(True)
        said = lead.feed(b"bash: cannot set terminal process group (-1): Inappropriate ioctl for device\nbash: no")
        said += lead.feed(b" job control in this shell\nreal\nbash: no job control in this shell\n")
        self.assertEqual(said + lead.flush(), b"real\nbash: no job control in this shell\n")
        self.assertEqual(self.run_.Lead(False).feed(b"bash: no job control in this shell\n"),
                         b"bash: no job control in this shell\n")

    def test_the_default_shell_is_yours_and_reads_its_profile(self):
        self.assertEqual(self.run_.default_shell("/usr/bin/zsh"), ["/usr/bin/zsh", "-i", "-c"])
        self.assertEqual(self.run_.default_shell("/bin/bash"), ["/bin/bash", "-i", "-c"])
        self.assertEqual(self.run_.default_shell("/usr/bin/fish"), ["/usr/bin/fish", "-c"])
        self.assertEqual(self.run_.default_shell(""), ["/bin/sh", "-c"])

    def test_spans_are_said_in_the_largest_whole_unit(self):
        self.assertEqual([self.run_.span(s) for s in (1, 90, 300, 7200, 5400)],
                         ["1 S", "90 S", "5 MIN", "2 H", "90 MIN"])

    def test_tokens_that_are_not_what_they_should_be_take_the_defaults(self):
        told = self.run_.settings({"run": {"shell": "zsh", "limit": -1, "history": True}, "terminal": {"float": " "}})
        self.assertEqual((told["limit"], told["history"], told["terminal"]), (7200, 20, "foot"))
        self.assertIsInstance(told["shell"], list)


@unittest.skipIf(NODE is None, "node is not installed")
class Rows(unittest.TestCase):
    """The page's rows, Run.js, through node."""

    def js(self, expression):
        program = ("const vm = require('vm'); const fs = require('fs');"
                   "const ctx = {}; vm.createContext(ctx);"
                   "vm.runInContext(fs.readFileSync(process.argv[1], 'utf8').replace(/^\\.pragma.*$/m, ''), ctx);"
                   "console.log(JSON.stringify(vm.runInContext(process.argv[2], ctx)));")
        done = subprocess.run([NODE, "-e", program, str(RUN_JS), expression], capture_output=True, text=True,
                              timeout=30)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_a_running_row_says_how_long_and_shows_its_output(self):
        row = self.js('entry(\'{"id":"18f-abcdef","command":"make x","running":true,"took":200}\', "/b/", w => w)')
        self.assertEqual((row["name"], row["genericName"], row["command"], row["plain"]),
                         ("make x", "RUNNING 3 MIN", ["/b/lcars-run", "show", "18f-abcdef"], True))

    def test_a_private_running_row_names_no_command(self):
        row = self.js('entry(\'{"id":"18f-abcdef","private":true,"running":true,"took":5}\', "/b/", w => w)')
        self.assertEqual((row["name"], row["genericName"], row["command"]), ("PRIVATE", "RUNNING 5 S",
                                                                             ["/b/lcars-run", "show", "18f-abcdef"]))

    def test_an_earlier_row_runs_its_command_again(self):
        for told, said in (('"exit":0', "DONE"), ('"exit":2', "EXIT 2"), ('"stopped":true', "STOPPED"),
                           ('"exit":null,"signal":9', "SIGNAL 9")):
            with self.subTest(said=said):
                row = self.js('entry(\'{"id":"1","command":"make x","running":false,%s}\', "/b/", w => w)' % told)
                self.assertEqual((row["genericName"], row["command"]), (said, ["/b/lcars-run", "start", "--", "make x"]))

    def test_a_line_that_is_no_run_is_never_shown(self):
        self.assertTrue(self.js('entry("not json", "/b/", w => w)')["noDisplay"])
        self.assertTrue(self.js('entry(\'{"running":false}\', "/b/", w => w)')["noDisplay"])

    def test_the_typed_row_runs_the_text_as_typed(self):
        row = self.js('typed(" make x ", "/b/", w => w.toLowerCase())')
        self.assertEqual((row["name"], row["genericName"], row["command"], row["plain"]),
                         (" make x ", "private", ["/b/lcars-run", "start", "--", " make x "], True))
        self.assertEqual(self.js('typed("make", "/b/", w => w)')["genericName"], "RUN")
        self.assertIsNone(self.js('typed("   ", "/b/", w => w)'))

    def test_durations(self):
        self.assertEqual(self.js("[0, 59, 60, 3599, 3600, 7260, 200000].map(took)"),
                         ["0 S", "59 S", "1 MIN", "59 MIN", "1 H", "2 H 1 MIN", "55 H 33 MIN"])


if __name__ == "__main__":
    unittest.main()
