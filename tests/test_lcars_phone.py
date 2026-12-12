"""Phone block tests: lcars/bin/lcars-phone against stand-ins for kdeconnect-cli and busctl, and the
block's rules (lcars/quickshell/lcars/Modules/Phone.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No real phone, daemon, or bus is asked:
the stand-ins answer from a made-up list of phones, and log every call.
"""

import json
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-phone"
RULES = ROOT / "lcars" / "quickshell" / "lcars" / "Modules" / "Phone.js"
NODE = shutil.which("node")

# The stand-ins read $FAKE/phones.json: {"running": bool, "hang": "cli" | "busctl" | "", "fail":
# [word], "devices": [{"id", "name", "plugins", "charge", "charging", "network", "strength"}]}, where
# "devices" are the paired and reachable ones, and busctl fails each call that has a word of "fail"
# among its arguments, such as "NameHasOwner", "loadedPlugins", or "charge". Each appends its
# arguments, one call to a line, to $FAKE/calls,
# and kdeconnect-cli appends each action it is asked for to $FAKE/actions as "ring ID".
# Anything else they are asked fails. tools/stage sessions use the same two programs (STAND_INS).
STAND_IN_CLI = r"""
import json, os, sys, time
fake = os.environ["FAKE"]
args = sys.argv[1:]
with open(os.path.join(fake, "calls"), "a") as log:
    log.write("kdeconnect-cli " + " ".join(args) + "\n")
with open(os.path.join(fake, "phones.json")) as f:
    told = json.load(f)
if told.get("hang") == "cli":
    time.sleep(30)
devices = told.get("devices", []) if told.get("running", True) else []
if args == ["-a", "--id-name-only"]:
    for d in devices:
        print(d["id"], d["name"])
    if not devices:
        print("0 devices found", file=sys.stderr)
    sys.exit(0)
actions = {"--ring": "ring", "--ping": "ping", "--send-clipboard": "clip"}
if len(args) == 3 and args[0] in actions and args[1] == "-d":
    if not any(d["id"] == args[2] for d in devices):
        print("Couldn't find device with id \"%s\"." % args[2], file=sys.stderr)
        sys.exit(1)
    with open(os.path.join(fake, "actions"), "a") as log:
        log.write(actions[args[0]] + " " + args[2] + "\n")
    sys.exit(0)
print("stand-in kdeconnect-cli: not understood", file=sys.stderr)
sys.exit(1)
"""

STAND_IN_BUSCTL = r"""
import json, os, sys, time
fake = os.environ["FAKE"]
args = sys.argv[1:]
with open(os.path.join(fake, "calls"), "a") as log:
    log.write("busctl " + " ".join(args) + "\n")
with open(os.path.join(fake, "phones.json")) as f:
    told = json.load(f)
if told.get("hang") == "busctl":
    time.sleep(30)
if args[:3] != ["--user", "--auto-start=no", "--json=short"]:
    print("stand-in busctl: wants --user --auto-start=no --json=short", file=sys.stderr)
    sys.exit(1)
args = args[3:]
if any(word in args for word in told.get("fail", [])):
    print("Call failed: Connection timed out", file=sys.stderr)
    sys.exit(1)
def say(kind, data):
    print(json.dumps({"type": kind, "data": data}))
if args == ["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", "org.kde.kdeconnect"]:
    say("b", [bool(told.get("running", True))])
    sys.exit(0)
if not told.get("running", True) or len(args) < 4 or args[1] != "org.kde.kdeconnect":
    print("Call failed: The name is not activatable", file=sys.stderr)
    sys.exit(1)
parts = args[2].split("/")
device = next((d for d in told.get("devices", []) if len(parts) > 4 and parts[:4] == ["", "modules", "kdeconnect", "devices"] and d["id"] == parts[4]), None)
if device is None:
    print("Call failed: No such object path", file=sys.stderr)
    sys.exit(1)
plugin = parts[5] if len(parts) == 6 else ""
if args[0] == "call" and plugin == "" and args[3:] == ["org.kde.kdeconnect.device", "loadedPlugins"]:
    say("as", [device.get("plugins", [])])
    sys.exit(0)
props = {
    ("battery", "org.kde.kdeconnect.device.battery"): {"charge": ("i", device.get("charge", -1)), "isCharging": ("b", device.get("charging", False))},
    ("connectivity_report", "org.kde.kdeconnect.device.connectivity_report"): {
        "cellularNetworkType": ("s", device.get("network", "")), "cellularNetworkStrength": ("i", device.get("strength", -1))},
}
table = props.get((plugin, args[3])) if args[0] == "get-property" else None
if table is None or "kdeconnect_" + plugin not in device.get("plugins", []) or not args[4:] or any(p not in table for p in args[4:]):
    print("Failed to get property: No such interface", file=sys.stderr)
    sys.exit(1)
for p in args[4:]:
    say(*table[p])
"""

STAND_INS = {"kdeconnect-cli": STAND_IN_CLI, "busctl": STAND_IN_BUSCTL}
EVERY = ["kdeconnect_battery", "kdeconnect_connectivity_report", "kdeconnect_findmyphone", "kdeconnect_ping",
         "kdeconnect_clipboard"]

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results. NaN comes back as the string "NaN".
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args)),
    (key, value) => typeof value === "number" && isNaN(value) ? "NaN" : value));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def install_stand_ins(directory: Path):
    """Writes the two stand-ins into directory, run by this Python."""
    for name, body in STAND_INS.items():
        program = directory / name
        program.write_text("#!" + sys.executable + " -I\n" + body)
        program.chmod(0o755)


def phone(ident="phone_0001", name="Phone", plugins=EVERY, **rest):
    return dict({"id": ident, "name": name, "plugins": list(plugins)}, **rest)


class LcarsPhone(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-phone-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        install_stand_ins(self.bin)
        self.world([])

    def world(self, devices, running=True, hang="", fail=()):
        (self.fake / "phones.json").write_text(json.dumps({"running": running, "hang": hang, "fail": list(fail),
                                                           "devices": devices}))

    def run_script(self, *args, path=None):
        env = {"PATH": str(self.bin) if path is None else path, "FAKE": str(self.fake)}
        run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, env=env,
                             timeout=60)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip() else None)

    def calls(self):
        log = self.fake / "calls"
        return log.read_text().splitlines() if log.exists() else []

    def actions(self):
        log = self.fake / "actions"
        return log.read_text().splitlines() if log.exists() else []

    def test_one_phone_discharging_with_its_network(self):
        self.world([phone(charge=64, charging=False, network="LTE", strength=3)])
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told, {"kdeconnect": True, "running": True, "error": "", "devices": [
            {"id": "phone_0001", "name": "Phone", "charge": 64, "charging": False, "network": "LTE", "strength": 3,
             "can": ["ring", "ping", "clip"]}]})

    def test_a_charging_phone_and_a_second_without_battery_or_network(self):
        self.world([phone(charge=12, charging=True), phone("tablet_02", "Second Phone", ["kdeconnect_ping"])])
        devices = self.run_script()[1]["devices"]
        self.assertEqual(devices[0]["charge"], 12)
        self.assertTrue(devices[0]["charging"])
        self.assertEqual((devices[0]["network"], devices[0]["strength"]), ("", None))
        self.assertEqual(devices[1], {"id": "tablet_02", "name": "Second Phone", "charge": None, "charging": False,
                                      "network": "", "strength": None, "can": ["ping"]})

    def test_a_charge_the_phone_does_not_know_is_none(self):
        self.world([phone(charge=-1, charging=True, strength=-1, network="")])
        device = self.run_script()[1]["devices"][0]
        self.assertEqual((device["charge"], device["charging"], device["strength"]), (None, False, None))

    def test_no_phone_reachable(self):
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told, {"kdeconnect": True, "running": True, "error": "", "devices": []})

    def test_while_the_daemon_is_not_running_only_the_bus_is_asked(self):
        self.world([phone(charge=50)], running=False)
        told = self.run_script()[1]
        self.assertEqual(told, {"kdeconnect": True, "running": False, "error": "kdeconnectd is not running", "devices": []})
        self.assertEqual(len(self.calls()), 1)
        self.assertIn("NameHasOwner", self.calls()[0])

    def test_every_bus_call_starts_nothing(self):
        self.world([phone(charge=50, strength=2, network="5G")])
        self.run_script()
        bus = [c for c in self.calls() if c.startswith("busctl ")]
        self.assertEqual(len(bus), 4)
        for call in bus:
            self.assertTrue(call.startswith("busctl --user --auto-start=no --json=short "), call)

    def test_without_kdeconnect_cli_nothing_is_asked(self):
        empty = self.tmp / "empty"
        empty.mkdir()
        status, told = self.run_script(path=str(empty))
        self.assertEqual(status, 0)
        self.assertEqual(told, {"kdeconnect": False, "running": False, "error": "kdeconnect-cli is not on PATH", "devices": []})
        self.assertEqual(self.calls(), [])

    def test_a_program_that_hangs_is_given_up_on(self):
        self.world([phone(charge=50)], hang="cli")
        started = time.monotonic()
        status, told = self.run_script()
        self.assertLess(time.monotonic() - started, 20)
        self.assertEqual(status, 0)
        self.assertEqual(told["devices"], [])
        self.assertIn("no answer within", told["error"])

    def test_a_bus_that_fails_or_hangs_is_an_error_not_a_stopped_daemon(self):
        self.world([phone(charge=50)], fail=["NameHasOwner"])
        told = self.run_script()[1]
        self.assertEqual((told["running"], told["devices"]), (None, []))
        self.assertIn("Connection timed out", told["error"])
        self.world([phone(charge=50)], hang="busctl")
        started = time.monotonic()
        told = self.run_script()[1]
        self.assertLess(time.monotonic() - started, 20)
        self.assertEqual((told["running"], told["error"], told["devices"]), (None, "busctl gave no answer within 5 s", []))

    def test_a_device_that_cannot_be_read_is_an_error_with_what_was_read(self):
        self.world([phone(charge=50, network="LTE", strength=3)], fail=["loadedPlugins"])
        told = self.run_script()[1]
        self.assertTrue(told["running"])
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual((told["devices"][0]["charge"], told["devices"][0]["can"]), (None, []))
        self.world([phone(charge=50, network="LTE", strength=3)], fail=["charge"])
        told = self.run_script()[1]
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual([told["devices"][0][key] for key in ("charge", "network", "strength", "can")],
                         [None, "LTE", 3, ["ring", "ping", "clip"]])
        self.world([phone(charge=50, network="LTE", strength=3)], fail=["cellularNetworkType"])
        told = self.run_script()[1]
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual((told["devices"][0]["charge"], told["devices"][0]["strength"]), (50, None))

    def test_an_action_is_refused_while_the_bus_fails(self):
        self.world([phone(charge=50)], fail=["loadedPlugins"])
        status, told = self.run_script("ring", "phone_0001")
        self.assertEqual((status, told["done"]), (1, False))
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual(self.actions(), [])

    def test_a_failed_battery_reading_does_not_stop_an_action(self):
        self.world([phone(charge=50)], fail=["charge"])
        status, told = self.run_script("ring", "phone_0001")
        self.assertEqual((status, told["done"], told["error"]), (0, True, ""))
        self.assertEqual(self.actions(), ["ring phone_0001"])

    def test_an_id_that_is_no_path_element_is_left_out(self):
        self.world([phone("bad/id"), phone(charge=50)])
        self.assertEqual([d["id"] for d in self.run_script()[1]["devices"]], ["phone_0001"])

    def test_ring_ping_and_clip_reach_kdeconnect_cli(self):
        self.world([phone(charge=50)])
        for action in ("ring", "ping", "clip"):
            with self.subTest(action=action):
                self.assertEqual(self.run_script(action, "phone_0001"),
                                 (0, {"action": action, "id": "phone_0001", "done": True, "error": ""}))
        self.assertEqual(self.actions(), ["ring phone_0001", "ping phone_0001", "clip phone_0001"])

    def test_an_action_goes_only_to_a_reachable_phone_that_offers_it(self):
        self.world([phone(plugins=["kdeconnect_battery", "kdeconnect_ping"], charge=50)])
        status, told = self.run_script("ring", "phone_0001")
        self.assertEqual((status, told["done"], told["error"]), (1, False, "that device does not offer ring"))
        status, told = self.run_script("ping", "other_phone")
        self.assertEqual((status, told["error"]), (1, "no reachable device has that id"))
        self.world([phone(charge=50)], running=False)
        status, told = self.run_script("ring", "phone_0001")
        self.assertEqual((status, told["error"]), (1, "kdeconnectd is not running"))
        self.assertEqual(self.actions(), [])

    def test_a_wrong_argument_is_refused(self):
        for args in (["ring"], ["ring", "a/b"], ["lock", "phone_0001"], ["get", "x"], ["--pair"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args), (2, None))
        self.assertEqual(self.calls(), [])


@unittest.skipUnless(NODE, "node is not installed")
class PhoneRules(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(RULES)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    A = {"id": "aaa_1", "name": "Phone", "charge": 80, "charging": False, "strength": 2, "can": ["ring", "ping"]}
    B = {"id": "bbb_2", "name": "Work Phone", "charge": None, "charging": False, "strength": None, "can": []}

    def test_only_devices_with_an_id_are_kept(self):
        told = {"devices": [self.A, {"name": "no id"}, None, "x", {"id": ""}]}
        self.assertEqual(self.calls(["devices", told], ["devices", None], ["devices", {"devices": "x"}]),
                         [[self.A], [], []])

    def test_the_token_chooses_by_id_or_name_else_the_first(self):
        both = [self.A, self.B]
        picked = self.calls(["pick", both, "bbb_2"], ["pick", both, "Work Phone"], ["pick", both, "work phone"],
                            ["pick", both, ""], ["pick", both, "elsewhere"], ["pick", [], "Phone"])
        self.assertEqual([p and p["id"] for p in picked], ["bbb_2", "bbb_2", "bbb_2", "aaa_1", "aaa_1", None])

    def test_find_says_why_not(self):
        self.assertEqual(self.calls(["find", [self.A], "Tablet"], ["find", [self.A], " "]),
                         [{"device": None, "reason": "no reachable phone is called Tablet"},
                          {"device": None, "reason": "no phone named"}])

    def test_the_reading_and_its_charging_mark(self):
        charging = dict(self.A, charging=True)
        self.assertEqual(self.calls(["reading", self.A, "+"], ["reading", charging, "+"], ["reading", self.B, "+"],
                                    ["reading", None, "+"]),
                         ["80%", "80%+", "--", "--"])

    def test_level_alarm_strength_and_controls(self):
        charging = dict(self.A, charging=True)
        self.assertEqual(self.calls(["level", self.A], ["level", self.B], ["alarmed", self.A], ["alarmed", charging],
                                    ["alarmed", self.B], ["strength", self.A], ["strength", self.B],
                                    ["can", self.A, "ring"], ["can", self.A, "clip"], ["can", None, "ring"]),
                         [80, "NaN", True, False, False, 2, -1, True, False, False])

    def test_one_failed_look_does_not_empty_the_block(self):
        good = {"running": True, "error": "", "devices": [self.A]}
        failed = {"running": True, "error": "kdeconnect-cli gave no answer within 5 s", "devices": []}
        stopped = {"running": False, "error": "kdeconnectd is not running", "devices": []}
        unasked = {"running": None, "error": "busctl gave no answer within 5 s", "devices": []}
        unread = {"running": True, "error": "Call failed: Connection timed out",
                  "devices": [dict(self.A, charge=None, can=[])]}
        self.assertEqual(self.calls(["settle", good, failed, 0], ["settle", good, None, 1], ["settle", good, failed, 2],
                                    ["settle", None, "junk", 0], ["settle", good, stopped, 0], ["settle", failed, good, 2],
                                    ["settle", good, unasked, 0], ["settle", good, unread, 1], ["settle", good, unasked, 2]),
                         [{"told": good, "misses": 1}, {"told": good, "misses": 2}, {"told": failed, "misses": 3},
                          {"told": None, "misses": 1}, {"told": stopped, "misses": 0}, {"told": good, "misses": 0},
                          {"told": good, "misses": 1}, {"told": good, "misses": 2}, {"told": unasked, "misses": 3}])


if __name__ == "__main__":
    unittest.main()
