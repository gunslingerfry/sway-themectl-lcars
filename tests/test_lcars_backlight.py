"""Backlight block tests: lcars/bin/lcars-backlight against a made-up /sys/class/backlight and stand-ins
for busctl and brightnessctl, and the block's rules (lcars/quickshell/lcars/Backlight.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No real backlight is read or changed: the
stand-ins are the only programs on PATH while the helper would run one.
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
from unittest import mock

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-backlight"
LIB = ROOT / "lcars" / "quickshell" / "lcars" / "Backlight.js"
NODE = shutil.which("node")

# Appends its name and arguments to $FAKE/calls, and fails with $FAKE/<name>.fail on stderr when that
# file is there. Shell built-ins only, so PATH may hold nothing else.
STAND_IN = r"""#!/bin/sh
name=${0##*/}
printf '%s %s\n' "$name" "$*" >> "$FAKE/calls"
if [ -f "$FAKE/$name.fail" ]; then
    while IFS= read -r line; do printf '%s\n' "$line" >&2; done < "$FAKE/$name.fail"
    exit 1
fi
"""

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results.
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => {
    const result = lib[name](...args);
    return typeof result === "number" && isNaN(result) ? "NaN" : result;
})));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def helper_module():
    loader = SourceFileLoader("lcars_backlight", str(SCRIPT))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


class LcarsBacklight(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-backlight-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.sys = self.tmp / "backlight"
        self.sys.mkdir()

    def device(self, name, top, raw, kind="raw"):
        folder = self.sys / name
        folder.mkdir()
        for key, value in {"type": kind, "max_brightness": top, "brightness": raw, "actual_brightness": raw}.items():
            (folder / key).write_text("%s\n" % value)
        return folder

    def level(self, name):
        return int((self.sys / name / "brightness").read_text())

    def run_script(self, *args, env_root=False):
        env = {"PATH": "/nonexistent"}
        if env_root:
            env["LCARS_BACKLIGHT_ROOT"] = str(self.sys)
        else:
            args = ("--root", str(self.sys)) + args
        run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, env=env,
                             timeout=30)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip() else None)

    def test_it_takes_a_firmware_device_before_a_raw_one_and_skips_one_without_a_maximum(self):
        self.device("intel_backlight", 19393, 9000, "raw")
        self.device("acpi_video0", 100, 40, "firmware")
        self.device("broken", 0, 0, "firmware")
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told, {"device": "acpi_video0", "dir": str(self.sys / "acpi_video0"), "max": 100, "raw": 40,
                                "percent": 40, "via": "", "error": ""})

    def test_the_environment_variable_points_it_at_a_made_up_root(self):
        self.device("panel", 100, 70)
        self.assertEqual(self.run_script(env_root=True)[1]["device"], "panel")

    def test_without_a_device_it_says_none_and_a_change_fails(self):
        self.assertEqual(self.run_script(), (0, {"device": "", "dir": "", "max": 0, "raw": 0, "percent": 0, "via": "",
                                                 "error": ""}))
        status, told = self.run_script("up")
        self.assertEqual(status, 1)
        self.assertEqual(told["error"], "no backlight device")

    def test_a_half_per_cent_rounds_up_as_javascript_does(self):
        self.device("panel", 8, 1)
        self.assertEqual(self.run_script()[1]["percent"], 13)

    def test_set_rounds_to_the_nearest_unit_and_stops_at_the_floor(self):
        self.device("panel", 255, 100)
        self.assertEqual(self.run_script("set", "50")[1], {"device": "panel", "dir": str(self.sys / "panel"), "max": 255,
                                                          "raw": 128, "percent": 50, "via": "file", "error": ""})
        self.assertEqual(self.level("panel"), 128)
        self.assertEqual(self.run_script("set", "0")[1]["raw"], 3)          # 1% of 255 is 2.55: up to 3
        self.assertEqual(self.run_script("--floor", "20", "set", "5")[1]["raw"], 51)
        self.assertEqual(self.run_script("--floor", "0", "set", "0")[1]["raw"], 1)    # never 0
        self.assertEqual(self.run_script("set", "100")[1]["raw"], 255)

    def test_up_and_down_move_by_steps_of_the_maximum(self):
        self.device("intel_backlight", 19393, 9000)
        self.assertEqual(self.run_script("up")[1]["raw"], 9970)              # 9000 + 969.65
        self.assertEqual(self.run_script("down", "2")[1]["raw"], 8030)       # a notch at a time: 9000, then 8030
        self.assertEqual(self.run_script("--step", "10", "up", "3")[1]["raw"], 13847)   # 9969, 11908, 13847
        self.assertEqual(self.level("intel_backlight"), 13847)

    def test_several_notches_at_once_end_where_the_same_singly_would(self):
        folder = self.device("panel", 7, 1)
        for top in (7, 10, 15, 30, 937):
            with self.subTest(top=top):
                ends = []
                for moves in ([("up",)] * 3, [("up", "3")]):
                    for key, value in {"max_brightness": top, "brightness": 1, "actual_brightness": 1}.items():
                        (folder / key).write_text("%s\n" % value)
                    for move in moves:
                        raw = self.run_script(*move)[1]["raw"]
                    ends.append(raw)
                self.assertEqual(ends[0], ends[1])

    def test_a_device_with_few_levels_still_moves_one_at_a_time(self):
        self.device("panel", 7, 3)
        self.assertEqual(self.run_script("up")[1]["raw"], 4)                 # 5% of 7 rounds to nothing
        self.assertEqual(self.run_script("down")[1]["raw"], 3)
        self.assertEqual(self.run_script("--step", "50", "down")[1]["raw"], 1)  # 3 - 3.5, kept at 1

    def test_the_ends_change_nothing_and_say_so(self):
        self.device("panel", 100, 100)
        self.assertEqual(self.run_script("up")[1]["via"], "")
        (self.sys / "panel" / "brightness").write_text("1\n")
        status, told = self.run_script("down")
        self.assertEqual((status, told["raw"], told["via"]), (0, 1, ""))

    def test_down_never_raises_a_level_already_below_the_floor(self):
        self.device("panel", 100, 2)
        self.assertEqual(self.run_script("--floor", "10", "down")[1]["raw"], 2)
        self.assertEqual(self.run_script("--floor", "10", "up")[1]["raw"], 10)

    def test_wrong_arguments(self):
        self.device("panel", 100, 50)
        for args in (["set"], ["set", "101"], ["set", "x"], ["set", "nan"], ["up", "0"], ["up", "1.5"],
                     ["down", "2", "3"], ["--step", "0", "up"], ["--floor", "200"], ["dim"], ["--root"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args)[0], 2)
        self.assertEqual(self.level("panel"), 50)


class SystemDevice(unittest.TestCase):
    """The helper's way of changing a real device, with stand-ins for busctl and brightnessctl."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-backlight-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        self.module = helper_module()
        patch = mock.patch.dict(os.environ, {"PATH": str(self.bin), "FAKE": str(self.fake)})
        patch.start()
        self.addCleanup(patch.stop)

    def stand_in(self, name):
        program = self.bin / name
        program.write_text(STAND_IN)
        program.chmod(0o755)

    def calls(self):
        path = self.fake / "calls"
        return path.read_text().splitlines() if path.exists() else []

    def test_logind_first(self):
        self.stand_in("busctl")
        self.stand_in("brightnessctl")
        self.assertEqual(self.module.write(Path("/sys/class/backlight/panel"), 42, False), ("logind", ""))
        self.assertEqual(self.calls(), ["busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto "
                                        "org.freedesktop.login1.Session SetBrightness ssu backlight panel 42"])

    def test_brightnessctl_when_logind_refuses(self):
        self.stand_in("busctl")
        self.stand_in("brightnessctl")
        (self.fake / "busctl.fail").write_text("Call failed: Access denied\n")
        self.assertEqual(self.module.write(Path("/sys/class/backlight/panel"), 42, False), ("brightnessctl", ""))
        self.assertEqual(self.calls()[1], "brightnessctl -q -c backlight -d panel set 42")

    def test_why_not_when_neither_can(self):
        self.assertEqual(self.module.write(Path("/sys/class/backlight/panel"), 42, False),
                         ("", "neither busctl nor brightnessctl is installed"))
        self.stand_in("busctl")
        (self.fake / "busctl.fail").write_text("Call failed: Access denied\n")
        self.assertEqual(self.module.write(Path("/sys/class/backlight/panel"), 42, False),
                         ("", "logind: Call failed: Access denied"))


@unittest.skipUnless(NODE, "node is not installed")
class BacklightRules(unittest.TestCase):
    def call(self, *calls):
        run = subprocess.run([NODE, "-e", HARNESS, str(LIB)], input=json.dumps(calls), capture_output=True, text=True,
                             timeout=30)
        self.assertEqual(run.returncode, 0, run.stderr)
        return json.loads(run.stdout)

    def test_tokens(self):
        self.assertEqual(self.call(["step", 10], ["step", 0], ["step", "5"], ["step", None], ["step", 101]),
                         [10, 5, 5, 5, 5])
        self.assertEqual(self.call(["floor", 0], ["floor", 20], ["floor", -1], ["floor", "x"]), [0, 20, 1, 1])

    def test_the_per_cent_agrees_with_the_helper(self):
        module = helper_module()
        pairs = [(raw, top) for top in (1, 7, 8, 15, 100, 255, 937, 19393) for raw in range(0, top + 1, max(1, top // 40))]
        got = self.call(*[["percent", raw, top] for raw, top in pairs])
        self.assertEqual(got, [module.percent(raw, top) for raw, top in pairs])
        self.assertEqual(self.call(["percent", 0, 0]), ["NaN"])

    def test_refusal(self):
        self.assertEqual(self.call(["refusal", 40], ["refusal", 0], ["refusal", 100], ["refusal", 101],
                                   ["refusal", "40"], ["refusal", None]),
                         ["", "", "", "a level runs from 0 to 100 per cent", "not a number", "not a number"])

    def test_notches_add_up_and_a_level_replaces_what_waits(self):
        self.assertEqual(self.call(["queue", [], {"notches": 1}],
                                   ["queue", [{"notches": 2}], {"notches": 1}],
                                   ["queue", [{"notches": 1}], {"notches": -1}],
                                   ["queue", [{"percent": 30}], {"notches": -2}],
                                   ["queue", [{"notches": 3}, {"percent": 30}], {"percent": 60}],
                                   ["queue", [], {"notches": 0}]),
                         [[{"notches": 1}], [{"notches": 3}], [], [{"percent": 30}, {"notches": -2}],
                          [{"percent": 60}], []])

    def test_the_helper_arguments(self):
        self.assertEqual(self.call(["args", {"notches": 2}, 5, 1], ["args", {"notches": -300}, 2.5, 0],
                                   ["args", {"percent": 40}, 5, 1]),
                         [["--step", "5", "--floor", "1", "up", "2"], ["--step", "2.5", "--floor", "0", "down", "100"],
                          ["--step", "5", "--floor", "1", "set", "40"]])


if __name__ == "__main__":
    unittest.main()
