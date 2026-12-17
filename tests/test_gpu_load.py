"""GPU and load meter tests: the rules in Sidebar/GpuLoad.js, run with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Skipped when node is not installed.
"""

import json
import math
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SIDEBAR = ROOT / "lcars" / "quickshell" / "lcars" / "Sidebar"
LIBRARY = SIDEBAR / "GpuLoad.js"
NODE = shutil.which("node")
GIB = 1073741824

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results. NaN, which JSON lacks, comes back as the string "NaN".
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"), (key, value) => value === "NaN" ? NaN : value);
const results = calls.map(([name, ...args]) => lib[name](...args) ?? null);
process.stdout.write(JSON.stringify(results, (key, value) => Number.isNaN(value) ? "NaN" : value));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def card(directory, driver, total="", hwmon=""):
    return "\t".join([directory, driver, str(total), hwmon])


@unittest.skipUnless(NODE, "node is not installed")
class GpuLoad(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(LIBRARY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def call(self, name, *args):
        return self.calls([name, *args])[0]

    def test_the_amdgpu_card_with_the_most_memory_is_read(self):
        lines = "\n".join([
            card("/sys/class/drm/card0/device", "amdgpu", GIB // 2, "/h/hwmon3"),
            card("/sys/class/drm/card1/device", "amdgpu", 16 * GIB, "/h/hwmon5"),
            card("/sys/class/drm/card2/device", "nvidia"),
            "",
        ])
        self.assertEqual(self.call("pickCard", lines),
                         {"dir": "/sys/class/drm/card1/device", "hwmon": "/h/hwmon5", "memTotal": 16 * GIB})

    def test_no_card_but_amdgpu_is_read(self):
        lines = "\n".join([card("/sys/class/drm/card0/device", "i915"), card("/sys/class/drm/card1/device", "nouveau", GIB)])
        self.assertEqual(self.calls(["pickCard", lines], ["pickCard", ""]), [None, None])

    def test_an_amdgpu_card_without_its_memory_size_is_left_out(self):
        self.assertIsNone(self.call("pickCard", card("/sys/class/drm/card0/device", "amdgpu", "", "/h/hwmon1")))

    def test_a_card_without_hwmon_is_read_without_a_temperature(self):
        self.assertEqual(self.calls(["pickCard", card("/d", "amdgpu", GIB)], ["pickCard", f"/d\tamdgpu\t{GIB}"]),
                         [{"dir": "/d", "hwmon": "", "memTotal": GIB}] * 2)

    def test_a_sleeping_card_is_not_read(self):
        self.assertEqual(self.calls(["awake", "active\n"], ["awake", "suspended\n"], ["awake", "suspending"],
                                    ["awake", "resuming"], ["awake", "unsupported"]),
                         [True, False, False, True, True])

    def test_the_usage_is_the_mean_of_the_samples(self):
        self.assertEqual(self.calls(["mean", [0, 0, 23, 0, 100]], ["mean", [50]], ["mean", []]), [24.6, 50, "NaN"])

    def test_sysfs_numbers(self):
        self.assertEqual(self.calls(["number", "23\n"], ["number", ""], ["number", "x"], ["number", "1.5"],
                                    ["celsius", "47000\n"], ["celsius", ""]),
                         [23, "NaN", "NaN", "NaN", 47, "NaN"])
        self.assertEqual(self.calls(["number", "-5\n"], ["celsius", "-2500"]), [-5, -2.5])

    def test_a_card_limit_sets_the_temperature_rules(self):
        self.assertEqual(self.call("tempRules", 94, 85, 95, 100), {"warn": 84, "crit": 94, "max": 100})
        self.assertEqual(self.call("tempRules", 110, 85, 95, 100), {"warn": 100, "crit": 110, "max": 120})

    def test_without_a_sane_limit_the_cpu_rules_hold(self):
        cpu = {"warn": 85, "crit": 95, "max": 100}
        self.assertEqual(self.calls(["tempRules", "NaN", 85, 95, 100], ["tempRules", -273.15, 85, 95, 100],
                                    ["tempRules", 255, 85, 95, 100]), [cpu, cpu, cpu])

    def test_a_card_limit_counts_from_40_to_150(self):
        cpu = {"warn": 85, "crit": 95, "max": 100}
        self.assertEqual(self.calls(["tempRules", 39.9, 85, 95, 100], ["tempRules", 40, 85, 95, 100],
                                    ["tempRules", 150, 85, 95, 100], ["tempRules", 150.1, 85, 95, 100]),
                         [cpu, {"warn": 30, "crit": 40, "max": 100}, {"warn": 140, "crit": 150, "max": 160}, cpu])

    def test_the_load_averages(self):
        self.assertEqual(self.calls(["loads", "2.38 3.60 4.79 1/2857 261830\n"], ["loads", ""]),
                         [[2.38, 3.6, 4.79], ["NaN", "NaN", "NaN"]])

    def test_uptime_in_short(self):
        self.assertEqual(self.calls(["uptime", "597014.46 9074297.30\n"], ["uptime", "x"]), [597014.46, "NaN"])
        self.assertEqual(self.calls(["upShort", 597014.46], ["upShort", 5 * 3600 + 59 * 60], ["upShort", 12 * 60 + 59],
                                    ["upShort", 30], ["upShort", 86400], ["upShort", "NaN"]),
                         ["UP 6 D", "UP 5 H", "UP 12 MIN", "UP 0 MIN", "UP 1 D", ""])

    def test_uptime_in_short_at_its_edges(self):
        self.assertEqual(self.calls(["upShort", 3600], ["upShort", 3599], ["upShort", 86399], ["upShort", -1]),
                         ["UP 1 H", "UP 59 MIN", "UP 23 H", ""])

    def test_the_load_scale_is_in_multiples_of_the_threads(self):
        self.assertEqual(self.call("loadScale", 16, None, None), {"warn": 16, "crit": 32, "max": 32})
        self.assertEqual(self.call("loadScale", 8, 0.5, 3), {"warn": 4, "crit": 24, "max": 24})

    def test_a_bad_load_token_takes_its_default_and_a_warning_never_passes_the_critical(self):
        self.assertEqual(self.calls(["loadScale", 4, "high", -1], ["loadScale", 4, 3, 1], ["loadScale", 4, 0, 0]),
                         [{"warn": 4, "crit": 8, "max": 8}, {"warn": 4, "crit": 4, "max": 4}, {"warn": 4, "crit": 8, "max": 8}])
        self.assertEqual(self.calls(["multiple", 0, 2], ["multiple", 0.5, 2], ["multiple", "NaN", 1]), [2, 0.5, 1])

    def test_without_a_thread_count_the_load_has_no_scale(self):
        unknown = {"warn": "NaN", "crit": "NaN", "max": "NaN"}
        self.assertEqual(self.calls(["loadScale", 0, None, None], ["loadScale", "NaN", 1, 2], ["loadScale", 1, None, None]),
                         [unknown, unknown, {"warn": 1, "crit": 2, "max": 2}])

    def test_the_level_stays_full_past_the_top(self):
        self.assertEqual(self.calls(["level", 8, 32], ["level", 64, 32], ["level", -1, 32], ["level", "NaN", 32], ["level", 5, 0]),
                         [25, 100, 0, 0, 0])

    def test_readings(self):
        self.assertEqual(self.calls(["reading", 2.3456, 1, ""], ["reading", 23.4, 0, "%"], ["reading", "NaN", 0, "%"],
                                    ["reading", 2.25, 1, " GiB"]),
                         ["2.3", "23%", "--", "2.3 GiB"])
        self.assertTrue(math.isclose(self.call("gib", 3 * GIB / 2), 1.5))


class GpuLoadInQml(unittest.TestCase):
    """The rules the node tests above run are the ones the QML calls, and the QML keeps the rules of
    reading that only it holds. These read the source, as no QML runs here."""

    @staticmethod
    def source(*parts):
        return ROOT.joinpath(*parts).read_text(encoding="utf-8")

    def setUp(self):
        self.meters = (SIDEBAR.parent / "Modules" / "Meters.qml").read_text(encoding="utf-8")
        self.stats = (SIDEBAR / "GpuStats.qml").read_text(encoding="utf-8")

    def body(self, text, start):
        """The text from `start` to the end of the block it opens."""
        at = text.index(start)
        depth = 0
        for i in range(text.index("{", at), len(text)):
            depth += {"{": 1, "}": -1}.get(text[i], 0)
            if depth == 0:
                return text[at:i + 1]
        self.fail(f"no end to {start}")

    def test_the_meters_and_their_readers_call_the_library(self):
        for name in ["GpuLoad.loadScale(", "GpuLoad.tempRules(", "GpuLoad.level(", "GpuLoad.reading(", "GpuLoad.upShort("]:
            self.assertIn(name, self.meters)
        for name in ["GpuLoad.pickCard(", "GpuLoad.awake(", "GpuLoad.mean("]:
            self.assertIn(name, self.stats)
        self.assertIn("GpuLoad.loads(", (SIDEBAR / "SystemStats.qml").read_text(encoding="utf-8"))

    def test_a_sleeping_card_is_read_for_nothing_but_its_power_state(self):
        tick = self.body(self.stats, "function tick()")
        self.assertRegex(tick, r"if \(asleep\) \{\s*return;\s*\}")
        self.assertLess(tick.index("if (asleep)"), tick.index(".reload()"))
        status = self.body(self.stats, "id: statusFile")
        self.assertRegex(status, r"if \(root\.asleep\) \{\s*root\.sample\(0\);\s*\} else \{\s*busyFile\.reload\(\);")

    def test_the_card_is_sampled_every_200_ms_only_while_held(self):
        self.assertIn('readonly property bool sampling: holders.length > 0 && dir !== ""', self.stats)
        timers = re.findall(r"Timer \{(.*?)\n    \}", self.stats, re.S)
        self.assertEqual([re.search(r"interval: (\d+)", t)[1] for t in timers], ["200", "2000"])
        self.assertTrue(all("running: root.sampling" in t for t in timers))
        self.assertRegex(self.meters, r"readonly property bool wantsGpu: withGpu && metrics\.length > 0 && \(visible \|\| popup\.isOpen\)\n")

    def test_a_gpu_reading_goes_stale_never(self):
        tick = self.body(self.stats, "function tick()")
        self.assertRegex(tick, r"\n\s*busy = mean;")
        self.assertNotIn("isFinite(mean)", tick)
        hold = self.body(self.stats, "function hold(")
        self.assertRegex(hold, r"if \(holders\.length === 0\) \{[^}]*busy = NaN;[^}]*temp = NaN;[^}]*memUsed = NaN;")

    def test_the_gpu_block_waits_for_a_card(self):
        self.assertIn('(m.key !== "gpu" || GpuStats.dir !== "")', self.meters)

    def test_the_uptime_is_read_only_while_shown(self):
        self.assertIn("readonly property bool showsLoad: withLoad && (visible || popup.isOpen)", self.meters)
        reads = [m.start() for m in re.finditer(r"uptimeFile\.reload\(\)", self.meters)]
        self.assertTrue(reads)
        for at in reads:
            self.assertRegex(self.meters[:at], r"if \((root\.)?showsLoad\) \{\s*$")

    def test_the_load_scale_waits_for_the_thread_count(self):
        self.assertIn("GpuLoad.loadScale(SystemStats.threadsKnown ? SystemStats.threads : 0, ", self.meters)
        system = (SIDEBAR / "SystemStats.qml").read_text(encoding="utf-8")
        parse = self.body(system, "function parseCpu(")
        inner = self.body(parse, "if (lastCpu")
        self.assertIn("threads = Math.max(1, sample.length - 1);", parse.replace(inner, ""))

    def test_a_moved_card_opens_on_its_heir_whatever_it_showed(self):
        take = self.body(self.meters, "id: takeOver")
        self.assertIn("root.metrics.some(m => m.key === shared) ? shared : root.metrics[0]?.key", take)

    def test_the_bars_alarm_with_the_cell(self):
        for theme in ["lcars", "hairline"]:
            sidebar = ROOT / theme / "quickshell" / "lcars" / "Sidebar"
            meter = (sidebar / "SegmentMeter.qml").read_text(encoding="utf-8")
            self.assertIn("property real alarm: fraction", meter, theme)
            self.assertIn("alarm: root.alarmLevel / 100", (sidebar / "MeterCell.qml").read_text(encoding="utf-8"), theme)
        hairline = self.source("hairline", "quickshell", "lcars", "Sidebar", "SegmentMeter.qml")
        state = re.search(r"readonly property color state:(.*?)\n\n", hairline, re.S)[1]
        self.assertNotIn("fraction", state)
        lcars = self.source("lcars", "quickshell", "lcars", "Sidebar", "SegmentMeter.qml")
        tone = re.search(r"readonly property color tone:(.*?)\n\n", lcars, re.S)[1]
        self.assertNotIn("root.fraction", tone)
        self.assertIn("reached", tone)

    def test_every_fact_label_is_relabelled_with_its_words(self):
        self.assertIn("Theme.relabel(parent.modelData.label)", (SIDEBAR / "FactList.qml").read_text(encoding="utf-8"))
        labels = set(re.findall(r'\{ "label": "([^"]+)"', self.meters))
        self.assertIn("TEMP RULES", labels)
        for tokens in sorted(ROOT.glob("*/tokens.json")):
            relabel = json.loads(tokens.read_text(encoding="utf-8")).get("relabel", {})
            for label in labels:
                if label not in relabel and any(word in relabel for word in label.split()):
                    self.fail(f"{tokens.parent.name} renames a word of {label!r} but not {label!r}")

if __name__ == "__main__":
    unittest.main()
