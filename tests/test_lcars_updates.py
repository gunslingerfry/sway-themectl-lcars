"""Updates block tests: lcars/bin/lcars-updates against stand-ins for checkupdates, paru, yay, and
arch-audit, and the block's rules (lcars/quickshell/lcars/Modules/Updates.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No mirror, AUR, or security tracker is asked,
and nothing is upgraded: every program the helper runs is a stand-in in a temporary directory.
"""

import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-updates"
LIBRARY = ROOT / "lcars" / "quickshell" / "lcars" / "Modules" / "Updates.js"
NODE = shutil.which("node")

# A stand-in for one program, NAME, answering from files in $FAKE: NAME.err is printed on stderr,
# NAME.out on stdout, and NAME.status (default 0) is its exit status; NAME.wait makes it wait for
# $FAKE/go first. Each call appends "NAME ARGS" to $FAKE/calls, and checkupdates also the database
# it was given, and "locked" when that database holds a lock.
STAND_IN = r"""#!/bin/sh
name=${0##*/}
printf '%s %s\n' "$name" "$*" >> "$FAKE/calls"
[ "$name" = checkupdates ] && printf 'db %s\n' "$CHECKUPDATES_DB" >> "$FAKE/calls"
[ "$name" = checkupdates ] && [ -e "$CHECKUPDATES_DB/db.lck" ] && printf 'locked\n' >> "$FAKE/calls"
if [ -f "$FAKE/$name.wait" ]; then
    while [ ! -f "$FAKE/go" ]; do sleep 0.1; done
fi
[ -f "$FAKE/$name.err" ] && while IFS= read -r line; do printf '%s\n' "$line" >&2; done < "$FAKE/$name.err"
[ -f "$FAKE/$name.out" ] && while IFS= read -r line; do printf '%s\n' "$line"; done < "$FAKE/$name.out"
status=0
[ -f "$FAKE/$name.status" ] && read -r status < "$FAKE/$name.status"
exit "$status"
"""

REPO = "linux 6.18.1.arch1-1 -> 6.18.2.arch1-1\nopenssl 3.6.0-1 -> 3.6.1-1\nzlib 1:1.3.1-2 -> 1:1.3.1-3\n"
AUR = "acme-panel-bin 1.2.0-1 -> 1.3.0-1\n"
AUDIT = json.dumps([
    {"name": "AVG-1", "packages": ["openssl"], "status": "Fixed", "type": "denial of service", "severity": "Medium",
     "fixed": "3.6.1-1", "issues": ["CVE-2099-0001"]},
    {"name": "AVG-2", "packages": ["openssl", "zlib"], "status": "Fixed", "type": "arbitrary code execution",
     "severity": "Critical", "fixed": "3.6.1-1", "issues": ["CVE-2099-0002"]},
    {"name": "AVG-3", "packages": ["zlib"], "status": "Fixed", "type": "information disclosure", "severity": "Low",
     "fixed": "1:1.3.1-3", "issues": ["CVE-2099-0003"]},
])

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


def load():
    """The helper as a module, to reach its functions."""
    loader = importlib.machinery.SourceFileLoader("lcars_updates", str(SCRIPT))
    spec = importlib.util.spec_from_loader("lcars_updates", loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def update(name, old, new, source="repo", severity=""):
    return {"name": name, "old": old, "new": new, "source": source, "severity": severity}


class LcarsUpdates(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-updates-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        self.state = self.home / ".local" / "state" / "lcars"
        for tool in ("sh", "sleep"):
            (self.bin / tool).symlink_to(shutil.which(tool))
        self.have("checkupdates", "fakeroot")

    def have(self, *names):
        for name in names:
            stand_in = self.bin / name
            stand_in.write_text(STAND_IN)
            stand_in.chmod(0o755)

    def lose(self, *names):
        for name in names:
            (self.bin / name).unlink()

    def say(self, name, out=None, status=None, err=None):
        for suffix, text in (("out", out), ("status", status), ("err", err)):
            path = self.fake / (name + "." + suffix)
            if text is None:
                path.unlink(missing_ok=True)
            else:
                path.write_text(str(text) if suffix == "status" else text if text.endswith("\n") else text + "\n")

    def calls(self):
        path = self.fake / "calls"
        return path.read_text().splitlines() if path.exists() else []

    def forget_calls(self):
        (self.fake / "calls").unlink(missing_ok=True)

    def env(self):
        return {"PATH": str(self.bin), "FAKE": str(self.fake), "HOME": str(self.home)}

    def run_script(self, *args, stdin=""):
        run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], input=stdin, capture_output=True, text=True,
                             env=self.env(), timeout=60)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip().startswith("{") else run.stdout)

    def age_cache(self, seconds):
        """Moves the last look `seconds` into the past."""
        path = self.state / "updates.json"
        kept = json.loads(path.read_text())
        kept["tried"] -= seconds
        path.write_text(json.dumps(kept))

    def test_nothing_waits(self):
        self.say("checkupdates", status=2)
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual((told["available"], told["how"], told["count"], told["security"], told["updates"]),
                         (True, "arch", 0, 0, []))
        self.assertFalse(told["stale"])
        self.assertEqual(told["error"], "")
        self.assertGreater(told["checked"], 0)
        self.assertEqual(told["due"], told["tried"] + 3600)

    def test_checkupdates_keeps_its_database_in_the_state_directory(self):
        self.say("checkupdates", status=2)
        self.run_script()
        self.assertEqual(self.calls(), ["checkupdates --nocolor", "db " + str(self.state / "checkup-db")])

    def test_updates_from_the_repositories_the_aur_and_the_security_tracker(self):
        self.have("paru", "yay", "arch-audit")
        self.say("checkupdates", REPO)
        self.say("paru", AUR)
        self.say("arch-audit", AUDIT)
        told = self.run_script()[1]
        self.assertEqual(told["count"], 4)
        self.assertEqual(told["security"], 2)
        # Security fixes first, the worst first and then by name; the worst of a package's advisories.
        self.assertEqual(told["updates"], [
            update("openssl", "3.6.0-1", "3.6.1-1", severity="Critical"),
            update("zlib", "1:1.3.1-2", "1:1.3.1-3", severity="Critical"),
            update("acme-panel-bin", "1.2.0-1", "1.3.0-1", "aur"),
            update("linux", "6.18.1.arch1-1", "6.18.2.arch1-1"),
        ])
        self.assertIn("paru -Qua", self.calls())
        self.assertIn("arch-audit --json --upgradable", self.calls())
        self.assertFalse(any(call.startswith("yay") for call in self.calls()))
        self.assertEqual(told["upgrade"], "paru -Syu")

    def test_yay_when_there_is_no_paru_and_its_marks_are_skipped(self):
        self.have("yay")
        self.say("checkupdates", status=2)
        self.say("yay", "acme-panel-bin 1.2.0-1 -> 1.3.0-1 [8d21h]\nold-thing 1-1 -> 2-1 [ignored]\n")
        told = self.run_script()[1]
        self.assertEqual(told["updates"], [update("acme-panel-bin", "1.2.0-1", "1.3.0-1", "aur")])
        self.assertIn("yay -Qua", self.calls())
        self.assertEqual(told["upgrade"], "yay -Syu")

    def test_an_aur_helper_that_finds_nothing_exits_1_quietly(self):
        self.have("paru")
        self.say("checkupdates", status=2)
        self.say("paru", status=1)
        told = self.run_script()[1]
        self.assertEqual((told["count"], told["stale"]), (0, False))

    def test_a_kept_answer_is_given_until_the_interval_has_passed(self):
        self.say("checkupdates", REPO)
        first = self.run_script()[1]
        self.forget_calls()
        self.say("checkupdates", status=2)
        self.assertEqual(self.run_script("--interval", "30")[1]["count"], 3)
        self.assertEqual(self.calls(), [])
        self.age_cache(29 * 60)
        self.assertEqual(self.run_script("--interval", "30")[1]["count"], 3)
        self.assertEqual(self.calls(), [])
        self.age_cache(61)
        told = self.run_script("--interval", "30")[1]
        self.assertEqual(told["count"], 0)
        self.assertEqual(self.calls()[0], "checkupdates --nocolor")
        self.assertGreaterEqual(told["checked"], first["checked"])

    def test_check_looks_now(self):
        self.say("checkupdates", status=2)
        self.run_script()
        self.forget_calls()
        self.say("checkupdates", REPO)
        self.assertEqual(self.run_script("check")[1]["count"], 3)
        self.assertEqual(self.calls()[0], "checkupdates --nocolor")

    def test_the_interval_is_never_under_15_minutes(self):
        self.say("checkupdates", status=2)
        told = self.run_script("--interval", "1")[1]
        self.assertEqual(told["due"], told["tried"] + 15 * 60)

    def test_a_failed_look_keeps_the_last_good_answer_and_says_it_is_stale(self):
        self.have("arch-audit")
        self.say("checkupdates", REPO)
        self.say("arch-audit", AUDIT)
        good = self.run_script()[1]
        self.say("checkupdates", status=1, err="==> ERROR: Cannot fetch updates")
        self.say("arch-audit", status=1, err="Error: failed to get AVG json\nBecause: failed to fetch AVGs from URL")
        told = self.run_script("check")[1]
        self.assertEqual((told["count"], told["security"], told["updates"]), (3, 2, good["updates"]))
        self.assertTrue(told["stale"])
        self.assertEqual(told["error"], "checkupdates: Cannot fetch updates; arch-audit: failed to get AVG json")
        self.assertEqual(told["checked"], good["checked"])
        self.assertGreaterEqual(told["tried"], good["tried"])
        # A failed look is tried again after 5 minutes, not after the interval.
        self.assertEqual(told["due"], told["tried"] + 5 * 60)
        self.forget_calls()
        self.age_cache(4 * 60)
        self.assertTrue(self.run_script()[1]["stale"])
        self.assertEqual(self.calls(), [])
        self.age_cache(61)
        self.assertTrue(self.run_script()[1]["stale"])
        self.assertEqual(self.calls()[0], "checkupdates --nocolor")
        # And the next good one clears it.
        self.say("checkupdates", status=2)
        self.say("arch-audit", "[]")
        told = self.run_script("check")[1]
        self.assertEqual((told["count"], told["stale"], told["error"]), (0, False, ""))

    def test_a_failed_security_look_alone_waits_the_whole_interval(self):
        self.have("arch-audit")
        self.say("checkupdates", REPO)
        self.say("arch-audit", status=1, err="Error: failed to get AVG json")
        told = self.run_script("check")[1]
        self.assertEqual((told["count"], told["stale"]), (3, True))
        self.assertEqual(told["due"], told["tried"] + 60 * 60)      # the mirrors are not asked every 5 minutes
        self.forget_calls()
        self.age_cache(6 * 60)
        self.run_script()
        self.assertEqual(self.calls(), [])

    def test_a_failed_first_look_is_no_count_at_all(self):
        self.say("checkupdates", status=1, err="==> ERROR: Cannot fetch updates")
        told = self.run_script()[1]
        self.assertIsNone(told["count"])
        self.assertTrue(told["stale"])
        self.assertEqual(told["checked"], 0)

    def test_a_lock_left_in_the_database_copy_is_removed_before_a_look(self):
        (self.state / "checkup-db").mkdir(parents=True)
        (self.state / "checkup-db" / "db.lck").touch()
        self.say("checkupdates", REPO)
        self.assertEqual(self.run_script()[1]["count"], 3)
        self.assertNotIn("locked", self.calls())

    def test_an_unreachable_aur_keeps_its_last_list(self):
        self.have("paru")
        self.say("checkupdates", status=2)
        self.say("paru", AUR)
        self.run_script()
        self.say("paru", status=1, err="error: error sending request for url (https://aur.example/rpc)")
        told = self.run_script("check")[1]
        self.assertEqual(told["updates"], [update("acme-panel-bin", "1.2.0-1", "1.3.0-1", "aur")])
        self.assertEqual(told["error"], "paru: error sending request for url (https://aur.example/rpc)")
        self.assertTrue(told["stale"])

    def test_a_command_of_your_own_in_place_of_the_arch_programs(self):
        self.have("paru", "arch-audit")
        script = self.tmp / "check.sh"
        script.write_text("printf 'alpha 1.0 2.0\\nbeta 3.1\\ngamma 1 -> 2\\ndelta\\n\\n'\n")
        told = self.run_script("--check", "sh " + str(script))[1]
        self.assertEqual(told["how"], "command")
        self.assertEqual(told["updates"], [update("alpha", "1.0", "2.0"), update("beta", "", "3.1"),
                                           update("delta", "", ""), update("gamma", "1", "2")])
        self.assertEqual(self.calls(), [])

    def test_a_command_of_your_own_that_fails_is_a_failed_look(self):
        self.lose("checkupdates")
        told = self.run_script("--check", "echo 'no network' >&2; exit 3")[1]
        self.assertEqual((told["available"], told["count"], told["stale"]), (True, None, True))
        self.assertEqual(told["error"], "updates.check: no network")

    def test_another_command_is_another_answer(self):
        self.say("checkupdates", REPO)
        self.run_script()
        self.assertEqual(self.run_script("--check", "echo one 1 2")[1]["count"], 1)
        self.forget_calls()
        self.assertEqual(self.run_script()[1]["count"], 3)
        self.assertEqual(self.calls()[0], "checkupdates --nocolor")

    def test_without_checkupdates_or_a_command_nothing_is_available(self):
        self.lose("checkupdates")
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual((told["available"], told["how"], told["count"], told["upgrade"]), (False, "", None, ""))
        self.assertFalse((self.state / "updates.json").exists())

    def test_without_fakeroot_checkupdates_is_no_way_to_look(self):
        self.lose("fakeroot")
        told = self.run_script()[1]
        self.assertEqual((told["available"], told["how"]), (False, ""))
        self.assertEqual(self.calls(), [])

    def test_the_default_upgrade_follows_what_is_installed(self):
        self.say("checkupdates", status=2)
        self.assertEqual(self.run_script()[1]["upgrade"], "")
        self.have("pacman")
        self.assertEqual(self.run_script()[1]["upgrade"], "sudo pacman -Syu")
        self.have("yay")
        self.assertEqual(self.run_script()[1]["upgrade"], "yay -Syu")
        self.have("paru")
        self.assertEqual(self.run_script()[1]["upgrade"], "paru -Syu")

    def test_upgrade_runs_the_command_and_the_next_get_looks_again(self):
        self.say("checkupdates", REPO)
        self.run_script()
        self.forget_calls()
        status, out = self.run_script("upgrade", "printf 'upgraded %s\\n' \"$0\"")
        self.assertEqual(status, 0)
        self.assertIn("upgraded sh", out)
        self.assertIn("Press Enter to close", out)
        self.assertTrue((self.state / "updates-upgraded").exists())
        self.assertEqual(self.calls(), [])
        self.say("checkupdates", status=2)
        self.assertEqual(self.run_script()[1]["count"], 0)
        self.assertEqual(self.calls()[0], "checkupdates --nocolor")
        # Once looked at after it, the upgrade asks for no more looks.
        self.forget_calls()
        self.run_script()
        self.assertEqual(self.calls(), [])

    def test_a_failed_upgrade_says_so(self):
        status, out = self.run_script("upgrade", "exit 4")
        self.assertEqual(status, 1)
        self.assertIn("ended with status 4", out)

    def test_never_two_looks_at_once(self):
        self.say("checkupdates", REPO)
        (self.fake / "checkupdates.wait").touch()
        answers = []

        def ask():
            answers.append(self.run_script()[1])

        threads = [threading.Thread(target=ask) for _ in range(2)]
        for thread in threads:
            thread.start()
        deadline = time.monotonic() + 20
        while not self.calls() and time.monotonic() < deadline:
            time.sleep(0.1)
        time.sleep(1.0)
        (self.fake / "go").touch()
        for thread in threads:
            thread.join(60)
        self.assertEqual([call for call in self.calls() if call.startswith("checkupdates")], ["checkupdates --nocolor"])
        self.assertEqual([answer["count"] for answer in answers], [3, 3])

    def test_a_wrong_argument_is_refused(self):
        for args in (["--interval"], ["--interval", "soon"], ["upgrade"], ["upgrade", " "], ["now"], ["get", "x"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args)[0], 2)


class Timeouts(unittest.TestCase):
    def setUp(self):
        self.module = load()
        self.module.GRACE = 1
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-updates-timeouts-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)

    def test_a_program_that_gives_no_answer_is_stopped_with_its_children(self):
        started = time.monotonic()
        status, out, err = self.module.run(["sh", "-c", "sleep 30 & sleep 30; echo late"], 1)
        self.assertLess(time.monotonic() - started, 10)
        self.assertEqual((status, out, err), (None, "", "no answer within 1 s"))

    def test_a_program_out_of_time_may_clean_up_first(self):
        mark = self.tmp / "cleaned"
        script = "trap 'touch \"$0\"; exit 1' TERM; while :; do sleep 0.1; done"
        status = self.module.run(["sh", "-c", script, str(mark)], 1)[0]
        self.assertIsNone(status)
        self.assertTrue(mark.exists())

    def test_a_program_that_ignores_sigterm_is_killed_after_the_grace(self):
        # It writes its process group to a file, so that a failure leaves nothing behind.
        group = self.tmp / "group"
        script = "echo $$ > \"$0\"; trap '' TERM; while :; do sleep 0.1; done"
        done = []
        asked = threading.Thread(target=lambda: done.append(self.module.run(["sh", "-c", script, str(group)], 1)[0]),
                                 daemon=True)
        asked.start()
        asked.join(10)
        if asked.is_alive():
            os.killpg(int(group.read_text()), 9)
            asked.join(10)
            self.fail("still running after the grace")
        self.assertEqual(done, [None])

    def test_every_program_a_look_runs_gets_a_timeout(self):
        given = []

        def run(argv, timeout, env=None):
            given.append((argv[0], timeout))
            return None, "", "no answer"

        self.module.run = run
        self.module.state_dir = lambda: self.tmp
        self.module.repo_part()
        self.module.aur_part("paru")
        self.module.audit_part()
        self.module.command_part("my-check")
        self.assertEqual([name for name, _ in given], ["checkupdates", "paru", "arch-audit", "sh"])
        most = max(self.module.LOOK_TIMEOUT, self.module.AUDIT_TIMEOUT)
        for name, timeout in given:
            with self.subTest(program=name):
                self.assertIsInstance(timeout, (int, float))
                self.assertTrue(0 < timeout <= most)


@unittest.skipUnless(NODE, "node is not installed")
class UpdatesRules(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LIBRARY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_the_interval_token(self):
        self.assertEqual(self.calls(["interval", None], ["interval", 5], ["interval", 90], ["interval", "x"], ["interval", -3]),
                         [60, 15, 90, 60, 60])

    def test_the_helpers_arguments(self):
        self.assertEqual(self.calls(["args", "/h", None, "", False], ["args", "/h", 30, " my-check ", True]),
                         [["/h", "--interval", "60", "get"], ["/h", "--interval", "30", "--check", "my-check", "check"]])

    def test_the_summary_never_turns_an_unknown_count_into_zero(self):
        unknown, known, junk = self.calls(["summary", {"count": None, "stale": True}],
                                          ["summary", {"count": 4, "security": 1, "stale": False, "checked": 100}],
                                          ["summary", "junk"])
        self.assertEqual(unknown, {"known": False, "count": 0, "security": 0, "stale": True, "checked": 0})
        self.assertEqual(known, {"known": True, "count": 4, "security": 1, "stale": False, "checked": 100})
        self.assertFalse(junk["known"])

    def test_the_wait_until_the_next_question(self):
        now = 1_000_000_000_000
        self.assertEqual(self.calls(["wait", {"due": now / 1000 + 600}, 60, now], ["wait", {"due": now / 1000 - 600}, 60, now],
                                    ["wait", {"due": now / 1000 + 99999}, 60, now], ["wait", None, 30, now]),
                         [605000, 60000, 3600000, 1800000])

    def test_how_long_ago(self):
        now = 1_000_000_000_000
        seconds = now / 1000
        self.assertEqual(self.calls(["ago", 0, now], ["ago", seconds - 20, now], ["ago", seconds - 720, now],
                                    ["ago", seconds - 3 * 3600, now], ["ago", seconds - 3 * 86400, now]),
                         ["NEVER", "JUST NOW", "12 MIN AGO", "3 H AGO", "3 D AGO"])

    def test_the_card_lists_security_fixes_first_under_their_headings(self):
        told = {"updates": [update("openssl", "1", "2", severity="High"), update("zlib", "1", "2"),
                            update("acme", "1", "2", "aur")]}
        lines = self.calls(["cardLines", told, 50])[0]
        self.assertEqual([line["key"] for line in lines],
                         ["heading:security", "update:repo:openssl", "heading:other", "update:repo:zlib", "update:aur:acme"])
        self.assertEqual([line.get("count") for line in lines if "heading" in line], [1, 2])
        # Without a security fix the others need no heading.
        lines = self.calls(["cardLines", {"updates": told["updates"][1:]}, 50])[0]
        self.assertEqual([line["key"] for line in lines], ["update:repo:zlib", "update:aur:acme"])

    def test_a_long_card_counts_the_rest(self):
        told = {"updates": [update("p%02d" % n, "1", "2") for n in range(30)]}
        lines = self.calls(["cardLines", told, 10])[0]
        self.assertEqual(len([line for line in lines if "update" in line]), 10)
        self.assertEqual(lines[-1], {"key": "more", "more": 20})
        self.assertEqual(self.calls(["cardLines", None, 10], ["cardLines", {"updates": [None, {}]}, 10]), [[], []])

    def test_the_terminal_gets_the_helper_and_the_command_as_whole_words(self):
        echo = Path(tempfile.mkdtemp(prefix="lcars-updates-term-"))
        self.addCleanup(shutil.rmtree, echo, ignore_errors=True)
        term = echo / "term"
        term.write_text("#!/bin/sh\nfor word; do printf '[%s]\\n' \"$word\"; done\n")
        term.chmod(0o755)
        argv = self.calls(["terminal", str(term) + " --app-id floating", "/bin/lcars-updates", "sudo pacman -Syu"])[0]
        out = subprocess.run(argv, capture_output=True, text=True, check=True).stdout
        self.assertEqual(out.splitlines(), ["[--app-id]", "[floating]", "[/bin/lcars-updates]", "[upgrade]", "[sudo pacman -Syu]"])
        self.assertEqual(self.calls(["terminal", "", "/h", "x"])[0][2], 'exec foot "$@"')


if __name__ == "__main__":
    unittest.main()
