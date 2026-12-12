"""Themes page tests: lcars/bin/lcars-themes against stand-ins for sway-themectl and notify-send, in a
made-up home directory.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
No theme is switched and no notification is sent.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-themes"

# `list` prints $FAKE/list, or fails with $FAKE/list.fail on stderr; `apply` appends its arguments to
# $FAKE/calls, prints $FAKE/apply.out, and exits with the number in $FAKE/apply.status (0 without one).
# With $FAKE/apply.sleep, `apply` first writes its session id to $FAKE/apply.sid, sleeps that many
# seconds, and then writes $FAKE/apply.done.
THEMECTL = r"""#!/bin/sh
case "$1" in
list)
    if [ -f "$FAKE/list.fail" ]; then
        while IFS= read -r line; do printf '%s\n' "$line" >&2; done < "$FAKE/list.fail"
        exit 1
    fi
    [ -f "$FAKE/list" ] || exit 0
    while IFS= read -r line; do printf '%s\n' "$line"; done < "$FAKE/list"
    ;;
apply)
    printf '%s\n' "$*" >> "$FAKE/calls"
    if [ -f "$FAKE/apply.sleep" ]; then
        read -r stat < /proc/$$/stat
        set -- $stat
        printf '%s\n' "$6" > "$FAKE/apply.sid"
        read -r seconds < "$FAKE/apply.sleep"
        sleep "$seconds"
        : > "$FAKE/apply.done"
    fi
    [ -f "$FAKE/apply.out" ] && while IFS= read -r line; do printf '%s\n' "$line"; done < "$FAKE/apply.out"
    status=0
    [ -f "$FAKE/apply.status" ] && read -r status < "$FAKE/apply.status"
    exit "$status"
    ;;
esac
"""

# Writes its arguments, one to a line, to $FAKE/notified, and adds a line to $FAKE/told for each call.
NOTIFY = r"""#!/bin/sh
for arg in "$@"; do printf '%s\n' "$arg"; done > "$FAKE/notified.new"
mv "$FAKE/notified.new" "$FAKE/notified"
printf 'told\n' >> "$FAKE/told"
"""

TOOL_LIST = "  acme/dusk\n* acme/panel\n  acme/plain\n  other/solo\n"


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LcarsThemes(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-themes-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.fake = self.tmp / "fake"
        self.home = self.tmp / "home"
        for directory in (self.bin, self.fake, self.home):
            directory.mkdir()
        self.stand_in("sway-themectl", THEMECTL)
        self.stand_in("notify-send", NOTIFY)
        # A shell and the tools the stand-ins use, beside them: PATH holds nothing else.
        for tool in ("sh", "mv", "sleep"):
            (self.bin / tool).symlink_to(shutil.which(tool))

    def stand_in(self, name, text):
        program = self.bin / name
        program.write_text(text)
        program.chmod(0o755)

    def say(self, name, text):
        (self.fake / name).write_text(text)

    def theme(self, qualified, extends="", role=None, built=None):
        directory = self.home / ".config" / "themes" / qualified
        directory.mkdir(parents=True)
        (directory / "theme.toml").write_text('schema = 1\nname = "%s"\nextends = "%s"\n'
                                              % (qualified.split("/")[1], extends))
        if role is not None:
            (directory / "tokens.json").write_text(json.dumps({"role": role}))
        if built is not None:
            (directory / "generated").mkdir()
            (directory / "generated" / "theme.json").write_text(json.dumps({"role": built}))

    def run_script(self, *args, path=None):
        env = {"PATH": str(self.bin) if path is None else path, "FAKE": str(self.fake), "HOME": str(self.home)}
        return subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, env=env,
                              timeout=60)

    def listed(self, **kwargs):
        run = self.run_script("list", **kwargs)
        self.assertEqual(run.returncode, 0, run.stderr)
        return [json.loads(line) for line in run.stdout.splitlines()]

    def wait_for(self, name):
        """The file the detached switch writes, once it is there; None after ten seconds."""
        for _ in range(100):
            if (self.fake / name).exists():
                return (self.fake / name).read_text()
            time.sleep(0.1)
        return None

    def notifications(self):
        """How many notifications were sent, once the detached switch has had a second to send another."""
        time.sleep(1)
        told = self.fake / "told"
        return len(told.read_text().splitlines()) if told.exists() else 0

    def test_the_active_theme_comes_first_and_the_rest_keep_the_tools_order(self):
        self.say("list", TOOL_LIST)
        themes = self.listed()
        self.assertEqual([t["theme"] for t in themes], ["acme/panel", "acme/dusk", "acme/plain", "other/solo"])
        self.assertEqual([t["active"] for t in themes], [True, False, False, False])
        self.assertEqual(themes[0], {"theme": "acme/panel", "set": "acme", "name": "panel", "active": True,
                                     "colors": []})

    def test_a_set_with_one_theme_and_none_active(self):
        self.say("list", "  acme/panel\n")
        self.assertEqual(self.listed(), [{"theme": "acme/panel", "set": "acme", "name": "panel", "active": False,
                                          "colors": []}])

    def test_an_empty_list_lists_nothing(self):
        self.say("list", "")
        self.assertEqual(self.listed(), [])

    def test_lines_that_name_no_theme_are_skipped(self):
        self.say("list", "sway-themectl: a warning\n\n* acme/panel\n  -bad/name\n  acme/panel\n  acme/dusk extra\n")
        self.assertEqual([t["theme"] for t in self.listed()], ["acme/panel"])

    def test_a_failing_tool_lists_nothing(self):
        self.say("list", TOOL_LIST)
        self.say("list.fail", "sway-themectl: something broke\n")
        run = self.run_script("list")
        self.assertEqual((run.returncode, run.stdout), (0, ""))

    def test_without_the_tool_nothing_is_listed(self):
        empty = self.tmp / "empty"
        empty.mkdir()
        run = self.run_script("list", path=str(empty))
        self.assertEqual((run.returncode, run.stdout, run.stderr), (0, "", ""))

    def test_colours_come_from_the_theme_and_the_themes_it_extends(self):
        self.say("list", "* acme/panel\n  acme/dusk\n  acme/plain\n")
        base = {"frame_primary": "#111111", "frame_secondary": "#222222", "frame_tertiary": "#333333",
                "frame_quaternary": "#444444", "focus": "#555555"}
        self.theme("acme/panel", role=base)
        self.theme("acme/dusk", extends="panel", role={"frame_primary": "#aa0000", "frame_tertiary": "teal"})
        self.theme("acme/plain", extends="missing")
        colours = {t["theme"]: t["colors"] for t in self.listed()}
        self.assertEqual(colours["acme/panel"], ["#111111", "#222222", "#333333", "#444444"])
        self.assertEqual(colours["acme/dusk"], ["#aa0000", "#222222", "#444444"])    # a name is no colour
        self.assertEqual(colours["acme/plain"], [])

    def test_a_built_theme_answers_from_its_merged_tokens(self):
        self.say("list", "* acme/panel\n")
        self.theme("acme/panel", role={"frame_primary": "#111111"}, built={"frame_primary": "#abcdef"})
        self.assertEqual(self.listed()[0]["colors"], ["#abcdef"])

    def test_a_theme_that_extends_itself_ends(self):
        self.say("list", "* acme/panel\n")
        self.theme("acme/panel", extends="panel", role={"frame_primary": "#111111"})
        self.assertEqual(self.listed()[0]["colors"], ["#111111"])

    def test_apply_returns_at_once_and_a_switch_that_works_says_nothing(self):
        self.say("apply.out", "switched\n")
        run = self.run_script("apply", "acme/dusk")
        self.assertEqual((run.returncode, run.stdout), (0, ""))
        self.assertEqual(self.wait_for("calls"), "apply acme/dusk\n")
        time.sleep(0.5)
        self.assertFalse((self.fake / "notified").exists())

    def test_apply_does_not_wait_for_the_switch_which_runs_in_a_session_of_its_own(self):
        self.say("apply.sleep", "3\n")
        began = time.monotonic()
        run = self.run_script("apply", "acme/dusk")
        self.assertLess(time.monotonic() - began, 2)
        self.assertEqual(run.returncode, 0)
        sid = self.wait_for("apply.sid")
        self.assertIsNotNone(sid)
        self.assertNotEqual(int(sid), os.getsid(0))     # so the frame's end does not end it
        self.assertIsNotNone(self.wait_for("apply.done"))

    def test_a_failed_switch_is_told_once_with_the_last_lines(self):
        self.say("apply.out", "one\ntwo\n\nthree\nfour <b>&\nfive\n")
        self.say("apply.status", "1\n")
        self.assertEqual(self.run_script("apply", "acme/dusk").returncode, 0)
        told = self.wait_for("notified")
        self.assertIsNotNone(told)
        self.assertEqual(told.splitlines(), ["-a", "Themes", "-u", "normal", "-h", "boolean:suppress-sound:true",
                                             "Theme not applied: acme/dusk",
                                             "two", "three", "four &lt;b&gt;&amp;", "five"])
        self.assertEqual(self.notifications(), 1)

    def test_a_silent_failure_says_how_it_ended(self):
        self.say("apply.status", "3\n")
        self.run_script("apply", "acme/dusk")
        self.assertEqual(self.wait_for("notified").splitlines()[-1], "sway-themectl exited 3")

    def test_a_wrong_argument_is_refused(self):
        for args in ([], ["list", "x"], ["apply"], ["apply", "--system"], ["apply", "panel"], ["apply", "a/b/c"]):
            with self.subTest(args=args):
                run = self.run_script(*args)
                self.assertEqual((run.returncode, run.stdout), (2, ""))
        self.assertFalse((self.fake / "calls").exists())


if __name__ == "__main__":
    unittest.main()
