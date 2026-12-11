"""Units block tests: lcars/bin/lcars-units against a stand-in for systemctl, and the block's lines
(lcars/quickshell/lcars/Modules/UnitLines.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No systemd manager is asked.
"""

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-units"
LINES = ROOT / "lcars" / "quickshell" / "lcars" / "Modules" / "UnitLines.js"
NODE = shutil.which("node")

# Answers for the system manager, or with --user first for the user manager, from files in $FAKE:
# <scope>.fail makes it fail with that file on stderr, else it prints <scope>.out. Every call's
# arguments are appended to $FAKE/calls. Shell built-ins only, so PATH may hold nothing else.
STAND_IN = r"""#!/bin/sh
scope=system
[ "$1" = "--user" ] && scope=user
printf '%s\n' "$*" >> "$FAKE/calls"
if [ -f "$FAKE/$scope.fail" ]; then
    while IFS= read -r line; do printf '%s\n' "$line" >&2; done < "$FAKE/$scope.fail"
    exit 1
fi
[ -f "$FAKE/$scope.out" ] || exit 0
while IFS= read -r line; do printf '%s\n' "$line"; done < "$FAKE/$scope.out"
"""

SYSTEM = ("backup.service loaded failed failed Nightly backup to the NAS\n"
          "home-nas.mount loaded failed failed /home/nas\n"
          "odd@x\\x2dy.service not-found failed failed\n")
USER = "syncthing.service loaded failed failed Syncthing - Open Source Continuous File Synchronization\n"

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


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def unit(name, description=""):
    return {"name": name, "description": description}


class LcarsUnits(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-units-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        stand_in = self.bin / "systemctl"
        stand_in.write_text(STAND_IN)
        stand_in.chmod(0o755)

    def say(self, name, text):
        (self.fake / name).write_text(text)

    def run_script(self, *args, path=None):
        env = {"PATH": str(self.bin) if path is None else path, "FAKE": str(self.fake)}
        run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, env=env,
                             timeout=60)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip() else None)

    def test_both_managers_answer(self):
        self.say("system.out", SYSTEM)
        self.say("user.out", USER)
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told, {
            "systemctl": True, "ignored": 0, "count": 4,
            "system": {"asked": True, "error": "", "units": [
                unit("backup.service", "Nightly backup to the NAS"), unit("home-nas.mount", "/home/nas"),
                unit("odd@x\\x2dy.service")]},
            "user": {"asked": True, "error": "", "units": [
                unit("syncthing.service", "Syncthing - Open Source Continuous File Synchronization")]}})

    def test_it_asks_for_output_that_is_plain_to_parse(self):
        self.run_script()
        self.assertEqual((self.fake / "calls").read_text().splitlines(),
                         ["--failed --no-legend --plain --no-pager --full",
                          "--user --failed --no-legend --plain --no-pager --full"])

    def test_nothing_failed(self):
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told["count"], 0)
        self.assertEqual(told["system"], {"asked": True, "error": "", "units": []})
        self.assertEqual(told["user"], {"asked": True, "error": "", "units": []})

    def test_ignored_units_are_counted_apart_in_either_manager(self):
        self.say("system.out", SYSTEM)
        self.say("user.out", USER)
        told = self.run_script("--ignore", "*.mount", "--ignore", "syncthing.service", "--ignore", "Backup*")[1]
        self.assertEqual(told["ignored"], 2)
        self.assertEqual(told["count"], 2)
        self.assertEqual([u["name"] for u in told["system"]["units"]], ["backup.service", "odd@x\\x2dy.service"])
        self.assertEqual(told["user"]["units"], [])

    def test_a_manager_that_cannot_be_asked_says_why_and_the_other_still_counts(self):
        self.say("system.out", SYSTEM)
        self.say("user.fail", "\nFailed to connect to user scope bus via local transport\n")
        told = self.run_script()[1]
        self.assertEqual(told["user"], {"asked": False, "error": "Failed to connect to user scope bus via local transport",
                                        "units": []})
        self.assertTrue(told["system"]["asked"])
        self.assertEqual(told["count"], 3)

    def test_without_systemctl_nothing_is_asked(self):
        empty = self.tmp / "empty"
        empty.mkdir()
        status, told = self.run_script(path=str(empty))
        self.assertEqual(status, 0)
        self.assertFalse(told["systemctl"])
        self.assertEqual(told["count"], 0)
        for scope in ("system", "user"):
            self.assertEqual(told[scope], {"asked": False, "error": "systemctl is not on PATH", "units": []})
        self.assertFalse((self.fake / "calls").exists())

    def test_a_wrong_argument_is_refused(self):
        for args in (["--user"], ["--ignore"], ["name"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args), (2, None))


@unittest.skipUnless(NODE, "node is not installed")
class UnitLines(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LINES)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def told(self, system, user):
        return {"count": len(system) + len(user), "system": {"units": [unit(n) for n in system]},
                "user": {"units": [unit(n) for n in user]}}

    def test_a_service_loses_its_suffix_and_other_units_keep_theirs(self):
        self.assertEqual(self.calls(["shortName", "backup.service"], ["shortName", "home-nas.mount"],
                                    ["shortName", ".service"], ["shortName", "backup.timer"]),
                         ["backup", "home-nas.mount", ".service", "backup.timer"])

    def test_system_units_come_first_and_user_units_carry_the_mark(self):
        told = self.told(["a.service", "b.mount"], ["c.service"])
        self.assertEqual(self.calls(["lines", told, 4, "~"])[0], ["a", "b.mount", "~c"])

    def test_as_many_as_fit_and_then_the_rest_counted(self):
        told = self.told(["a.service", "b.service", "c.service"], ["d.service", "e.service"])
        fits, over, one = self.calls(["lines", told, 5, "~"], ["lines", told, 4, "~"], ["lines", told, 1, "~"])
        self.assertEqual(fits, ["a", "b", "c", "~d", "~e"])
        self.assertEqual(over, ["a", "b", "c", "+2"])
        self.assertEqual(one, ["+5"])

    def test_anything_but_the_helpers_answer_gives_no_lines(self):
        self.assertEqual(self.calls(["lines", None, 4, "~"], ["lines", "junk", 4, "~"], ["lines", {"system": {}}, 4, "~"]),
                         [[], [], []])


if __name__ == "__main__":
    unittest.main()
