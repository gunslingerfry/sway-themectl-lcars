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
# [word], "devices": [{"id", "name", "plugins", "charge", "charging", "network", "strength",
# "notifications", "player", "mount"}]}, where "devices" are the paired and reachable ones, and busctl
# fails each call that has a word of "fail" among its arguments, such as "NameHasOwner",
# "loadedPlugins", "charge", "activeNotifications", "appName", "player", or "isMounted". A device's
# "notifications" are [{"id", "app", "title", "text", "dismissable"}], in the order the daemon lists
# them; its "player" is {"player", "title", "artist", "playing"}, or absent for none; its "mount" is
# {"point"} for a mount that works or {"error"} for one that fails. Each stand-in appends its
# arguments, one call to a line, to $FAKE/calls, and each action it is asked for to $FAKE/actions,
# as "ring ID", "lock ID", "mount ID", "media ID PlayPause", or "dismiss ID NOTE"; a dismissed
# notification goes from phones.json, PlayPause turns "playing" over, and a mount that works is
# recorded there. Anything else they are asked fails. tools/stage sessions use the same two programs
# (STAND_INS).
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
actions = {"--ring": "ring", "--ping": "ping", "--send-clipboard": "clip", "--lock": "lock", "--mount": "mount",
           "--get-mount-point": ""}
if len(args) == 3 and args[0] in actions and args[1] == "-d":
    device = next((d for d in devices if d["id"] == args[2]), None)
    if device is None:
        print("Couldn't find device with id \"%s\"." % args[2], file=sys.stderr)
        sys.exit(1)
    if args[0] == "--get-mount-point":
        print(device.get("mount", {}).get("point", ""))
        sys.exit(0)
    with open(os.path.join(fake, "actions"), "a") as log:
        log.write(actions[args[0]] + " " + args[2] + "\n")
    if args[0] == "--lock":
        print("Requested to lock %s." % device["name"])
    if args[0] == "--mount" and "point" in device.get("mount", {}):
        device["mount"]["mounted"] = True
        with open(os.path.join(fake, "phones.json"), "w") as f:
            json.dump(told, f)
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
def done(action):
    with open(os.path.join(fake, "actions"), "a") as log:
        log.write(action + "\n")
    with open(os.path.join(fake, "phones.json"), "w") as f:
        json.dump(told, f)
    sys.exit(0)
if args == ["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", "org.kde.kdeconnect"]:
    say("b", [bool(told.get("running", True))])
    sys.exit(0)
if not told.get("running", True) or len(args) < 4 or args[1] != "org.kde.kdeconnect":
    print("Call failed: The name is not activatable", file=sys.stderr)
    sys.exit(1)
parts = args[2].split("/")
device = next((d for d in told.get("devices", []) if len(parts) > 4 and parts[:4] == ["", "modules", "kdeconnect", "devices"] and d["id"] == parts[4]), None)
plugin = parts[5] if len(parts) in (6, 7) else ""
note = next((n for n in (device or {}).get("notifications", []) if len(parts) == 7 and plugin == "notifications" and n["id"] == parts[6]), None)
if device is None or (plugin and "kdeconnect_" + plugin not in device.get("plugins", [])) or (len(parts) == 7 and note is None) or len(parts) > 7:
    print("Call failed: No such object path", file=sys.stderr)
    sys.exit(1)
call = (plugin, "note" if note else "", args[0], *args[3:])
if call == ("", "", "call", "org.kde.kdeconnect.device", "loadedPlugins"):
    say("as", [device.get("plugins", [])])
    sys.exit(0)
if call == ("notifications", "", "call", "org.kde.kdeconnect.device.notifications", "activeNotifications"):
    say("as", [[n["id"] for n in device.get("notifications", [])]])
    sys.exit(0)
if call == ("notifications", "note", "call", "org.kde.kdeconnect.device.notifications.notification", "dismiss"):
    device["notifications"].remove(note)
    done("dismiss %s %s" % (device["id"], note["id"]))
if call[:4] == ("mprisremote", "", "call", "org.kde.kdeconnect.device.mprisremote") and call[4:6] == ("sendAction", "s") and len(call) == 7:
    if call[6] == "PlayPause" and device.get("player"):
        device["player"]["playing"] = not device["player"].get("playing", False)
    done("media %s %s" % (device["id"], call[6]))
mount = device.get("mount", {})
if call == ("sftp", "", "call", "org.kde.kdeconnect.device.sftp", "isMounted"):
    say("b", [mount.get("mounted", False)])
    sys.exit(0)
if call == ("sftp", "", "call", "org.kde.kdeconnect.device.sftp", "getMountError"):
    say("s", [mount.get("error", "")])
    sys.exit(0)
player = device.get("player") or {}
props = {
    ("battery", "org.kde.kdeconnect.device.battery"): {"charge": ("i", device.get("charge", -1)), "isCharging": ("b", device.get("charging", False))},
    ("connectivity_report", "org.kde.kdeconnect.device.connectivity_report"): {
        "cellularNetworkType": ("s", device.get("network", "")), "cellularNetworkStrength": ("i", device.get("strength", -1))},
    ("mprisremote", "org.kde.kdeconnect.device.mprisremote"): {
        "player": ("s", player.get("player", "")), "playerList": ("as", [player["player"]] if player else []),
        "isPlaying": ("b", player.get("playing", False)), "title": ("s", player.get("title", "")), "artist": ("s", player.get("artist", ""))},
    ("notifications", "org.kde.kdeconnect.device.notifications.notification"): {
        "appName": ("s", (note or {}).get("app", "")), "title": ("s", (note or {}).get("title", "")),
        "text": ("s", (note or {}).get("text", "")), "dismissable": ("b", (note or {}).get("dismissable", False))},
}
table = props.get((plugin, args[3])) if args[0] == "get-property" and (plugin == "notifications") == (note is not None) else None
if table is None or not args[4:] or any(p not in table for p in args[4:]):
    print("Failed to get property: No such interface", file=sys.stderr)
    sys.exit(1)
for p in args[4:]:
    say(*table[p])
"""

STAND_INS = {"kdeconnect-cli": STAND_IN_CLI, "busctl": STAND_IN_BUSCTL}
EVERY = ["kdeconnect_battery", "kdeconnect_connectivity_report", "kdeconnect_findmyphone", "kdeconnect_ping",
         "kdeconnect_clipboard"]
# Every plugin the block knows of. A phone of the usual kind loads no lockdevice.
ALL = EVERY + ["kdeconnect_notifications", "kdeconnect_mprisremote", "kdeconnect_sftp", "kdeconnect_lockdevice"]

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


class StandIns:
    """A made-up world of phones behind the stand-ins, and the helper run in it."""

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


class LcarsPhone(StandIns, unittest.TestCase):
    def test_one_phone_discharging_with_its_network(self):
        self.world([phone(charge=64, charging=False, network="LTE", strength=3)])
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told, {"kdeconnect": True, "running": True, "error": "", "devices": [
            {"id": "phone_0001", "name": "Phone", "charge": 64, "charging": False, "network": "LTE", "strength": 3,
             "can": ["ring", "ping", "clip"], "notifications": None, "media": None}]})

    def test_a_charging_phone_and_a_second_without_battery_or_network(self):
        self.world([phone(charge=12, charging=True), phone("tablet_02", "Second Phone", ["kdeconnect_ping"])])
        devices = self.run_script()[1]["devices"]
        self.assertEqual(devices[0]["charge"], 12)
        self.assertTrue(devices[0]["charging"])
        self.assertEqual((devices[0]["network"], devices[0]["strength"]), ("", None))
        self.assertEqual(devices[1], {"id": "tablet_02", "name": "Second Phone", "charge": None, "charging": False,
                                      "network": "", "strength": None, "can": ["ping"], "notifications": None,
                                      "media": None})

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
        for args in (["ring"], ["ring", "a/b"], ["unlock", "phone_0001"], ["get", "x"], ["--pair"],
                     ["get", "--notifications", "all"], ["get", "--notifications", "100"], ["dismiss", "phone_0001"],
                     ["dismiss", "phone_0001", "1/2"], ["mount", "phone_0001", "1"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args), (2, None))
        self.assertEqual(self.calls(), [])


# Made-up notifications, in the order the daemon lists them, which is not the order they came in.
NOTES = [{"id": "3", "app": "Messages", "title": "Sam", "text": "Lunch at noon?", "dismissable": True},
         {"id": "12", "app": "Calendar", "title": "Stand-up", "text": "In 10 minutes", "dismissable": False},
         {"id": "7", "app": "Mail", "title": "Invoice", "text": "Line one\n  line two", "dismissable": True}]
TRACK = {"player": "Music", "title": "Made-up Song", "artist": "The Stand-ins", "playing": True}


class LcarsPhoneMore(StandIns, unittest.TestCase):
    """Notifications, the player, lock, and files."""

    def bus_calls(self, word):
        return [c for c in self.calls() if c.startswith("busctl ") and word in c.split()]

    def test_a_plain_look_reads_only_the_count(self):
        self.world([phone(plugins=ALL, notifications=NOTES, player=TRACK)])
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told["error"], "")
        self.assertEqual(told["devices"][0]["notifications"], {"count": 3, "list": None})
        self.assertEqual(self.bus_calls("appName"), [])
        # NameHasOwner, loadedPlugins, battery, network, activeNotifications, and the player.
        self.assertEqual(len([c for c in self.calls() if c.startswith("busctl ")]), 6)

    def test_the_texts_come_newest_first_as_many_as_asked(self):
        self.world([phone(plugins=ALL, notifications=NOTES)])
        told = self.run_script("get", "--notifications", "2")[1]
        self.assertEqual(told["error"], "")
        self.assertEqual(told["devices"][0]["notifications"], {"count": 3, "list": [
            {"id": "12", "app": "Calendar", "title": "Stand-up", "text": "In 10 minutes", "dismissable": False},
            {"id": "7", "app": "Mail", "title": "Invoice", "text": "Line one line two", "dismissable": True}]})
        self.assertEqual(len(self.bus_calls("appName")), 2)      # one call for each text, and none more

    def test_none_and_many_notifications(self):
        self.world([phone(plugins=ALL)])
        self.assertEqual(self.run_script("get", "--notifications", "5")[1]["devices"][0]["notifications"],
                         {"count": 0, "list": []})
        many = [{"id": str(n), "app": "App", "title": "Note %d" % n, "text": "", "dismissable": True} for n in range(40)]
        self.world([phone(plugins=ALL, notifications=many)])
        found = self.run_script("get", "--notifications", "5")[1]["devices"][0]["notifications"]
        self.assertEqual((found["count"], [n["id"] for n in found["list"]]), (40, ["39", "38", "37", "36", "35"]))
        self.assertEqual(len(self.bus_calls("appName")), 5)

    def test_none_asks_nothing_of_the_notifications(self):
        self.world([phone(plugins=ALL, notifications=NOTES)])
        self.assertIsNone(self.run_script("get", "--notifications", "none")[1]["devices"][0]["notifications"])
        self.assertEqual(self.bus_calls("activeNotifications"), [])
        self.assertIsNone(self.run_script("get", "--notifications", "count")[1]["devices"][0]["notifications"]["list"])

    def test_a_phone_without_the_plugins_offers_none_of_it(self):
        self.world([phone(notifications=NOTES, player=TRACK, mount={"point": "/run/phone"})])
        device = self.run_script("get", "--notifications", "5")[1]["devices"][0]
        self.assertEqual((device["can"], device["notifications"], device["media"]), (["ring", "ping", "clip"], None, None))
        self.assertEqual([c for c in self.calls() if "/notifications" in c or "/mprisremote" in c], [])

    def test_lock_and_files_only_where_the_phone_offers_them(self):
        self.world([phone(plugins=ALL), phone("phone_0002", "Second Phone", EVERY + ["kdeconnect_sftp"])])
        devices = self.run_script()[1]["devices"]
        self.assertEqual(devices[0]["can"], ["ring", "ping", "clip", "lock", "files", "media"])
        self.assertEqual(devices[1]["can"], ["ring", "ping", "clip", "files"])
        status, told = self.run_script("lock", "phone_0002")
        self.assertEqual((status, told["error"]), (1, "that device does not offer lock"))
        self.assertEqual(self.actions(), [])

    def test_a_player_and_none(self):
        self.world([phone(plugins=ALL, player=TRACK)])
        self.assertEqual(self.run_script()[1]["devices"][0]["media"], TRACK)
        self.world([phone(plugins=ALL)])
        told = self.run_script()[1]
        self.assertEqual((told["error"], told["devices"][0]["media"]), ("", None))

    def test_each_read_that_fails_is_an_error(self):
        for word, key in (("activeNotifications", "notifications"), ("player", "media")):
            with self.subTest(word=word):
                self.world([phone(plugins=ALL, notifications=NOTES, player=TRACK, charge=50)], fail=[word])
                told = self.run_script()[1]
                self.assertIn("Connection timed out", told["error"])
                self.assertIsNone(told["devices"][0][key])
                self.assertEqual(told["devices"][0]["charge"], 50)
        self.world([phone(plugins=ALL, notifications=NOTES)], fail=["appName"])
        told = self.run_script("get", "--notifications", "5")[1]
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual(told["devices"][0]["notifications"], {"count": 3, "list": []})

    def test_lock_and_the_player_reach_the_stand_ins(self):
        self.world([phone(plugins=ALL, player=TRACK)])
        for action in ("lock", "play", "previous", "next"):
            with self.subTest(action=action):
                self.assertEqual(self.run_script(action, "phone_0001"),
                                 (0, {"action": action, "id": "phone_0001", "done": True, "error": ""}))
        self.assertEqual(self.actions(), ["lock phone_0001", "media phone_0001 PlayPause", "media phone_0001 Previous",
                                          "media phone_0001 Next"])
        self.assertFalse(self.run_script()[1]["devices"][0]["media"]["playing"])

    def test_the_player_is_not_asked_while_the_phone_plays_nothing(self):
        self.world([phone(plugins=ALL)])
        status, told = self.run_script("play", "phone_0001")
        self.assertEqual((status, told["error"]), (1, "that device plays nothing"))
        self.world([phone(plugins=EVERY, player=TRACK)])
        self.assertEqual(self.run_script("next", "phone_0001")[1]["error"], "that device does not offer next")
        self.assertEqual(self.actions(), [])

    def test_dismiss_only_what_the_phone_allows(self):
        self.world([phone(plugins=ALL, notifications=NOTES)])
        self.assertEqual(self.run_script("dismiss", "phone_0001", "7"),
                         (0, {"action": "dismiss", "id": "phone_0001", "note": "7", "done": True, "error": ""}))
        self.assertEqual(self.actions(), ["dismiss phone_0001 7"])
        self.assertEqual(self.run_script()[1]["devices"][0]["notifications"]["count"], 2)
        status, told = self.run_script("dismiss", "phone_0001", "12")
        self.assertEqual((status, told["error"]), (1, "that notification cannot be dismissed"))
        status, told = self.run_script("dismiss", "phone_0001", "99")
        self.assertEqual((status, told["error"]), (1, "no such notification"))
        self.world([phone(notifications=NOTES)])
        status, told = self.run_script("dismiss", "phone_0001", "3")
        self.assertEqual((status, told["error"]), (1, "that device does not offer its notifications"))
        self.world([phone(plugins=ALL, notifications=NOTES)], fail=["activeNotifications"])
        status, told = self.run_script("dismiss", "phone_0001", "3")
        self.assertEqual(status, 1)
        self.assertIn("Connection timed out", told["error"])
        self.assertEqual(self.actions(), ["dismiss phone_0001 7"])

    def test_mount_says_where_or_why_not(self):
        self.world([phone(plugins=ALL, mount={"point": "/run/user/1000/phone_0001"})])
        self.assertEqual(self.run_script("mount", "phone_0001"),
                         (0, {"action": "mount", "id": "phone_0001", "path": "/run/user/1000/phone_0001", "done": True,
                              "error": ""}))
        self.assertEqual(self.actions(), ["mount phone_0001"])
        self.world([phone(plugins=ALL, mount={"error": "The phone's storage is locked"})])
        self.assertEqual(self.run_script("mount", "phone_0001"),
                         (1, {"action": "mount", "id": "phone_0001", "path": "", "done": False,
                              "error": "could not mount: The phone's storage is locked"}))
        self.world([phone(plugins=ALL, mount={"point": "/run/user/1000/phone_0001"})], fail=["isMounted"])
        status, told = self.run_script("mount", "phone_0001")
        self.assertEqual((status, told["path"]), (1, ""))
        self.assertIn("Connection timed out", told["error"])
        self.world([phone(plugins=EVERY, mount={"point": "/run/user/1000/phone_0001"})])
        self.assertEqual(self.run_script("mount", "phone_0001")[1]["error"], "that device does not offer mount")


@unittest.skipUnless(NODE, "node is not installed")
class PhoneRules(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(RULES)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    A = {"id": "aaa_1", "name": "Phone", "charge": 80, "charging": False, "strength": 2, "can": ["ring", "ping"]}
    B = {"id": "bbb_2", "name": "Work Phone", "charge": None, "charging": False, "strength": None, "can": []}

    def test_each_phone_is_shown_by_its_name_and_two_of_one_name_are_numbered(self):
        twin = {**self.A, "id": "ccc_3"}
        nameless = {"id": "ddd_4", "name": "  "}
        self.assertEqual(self.calls(["names", [self.A], "PHONE"], ["names", [self.A, self.B, twin], "PHONE"],
                                    ["names", [self.A, {**twin, "name": "phone"}, {**twin, "name": "Phone"}], "PHONE"],
                                    ["names", [nameless, {"id": "eee_5"}, self.B], "PHONE"], ["names", [], "PHONE"]),
                         [["Phone"], ["Phone", "Work Phone", "Phone 2"], ["Phone", "phone 2", "Phone 3"],
                          ["PHONE", "PHONE 2", "Work Phone"], []])

    def test_the_card_is_headed_by_the_names_and_names_a_phone_again_only_among_several(self):
        card = (ROOT / "lcars" / "quickshell" / "lcars" / "Popups" / "PhonePopup.qml").read_text(encoding="utf-8")
        self.assertIn('readonly property var names: PhoneLib.names(phones, Theme.label("phone", "PHONE"))\n', card)
        self.assertIn('        text: root.names.length > 0 ? root.names.join("  \\u00b7  ") : Theme.relabel("Phone")\n', card)
        self.assertIn('                            visible: root.phones.length > 1\n'
                      '                            text: root.nameById[entry.modelData] ?? ""\n', card)
        self.assertNotIn("root.phones.length\n", card.split("TitlePill {", 1)[1].split("}", 1)[0])       # no count in the title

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
                          {"told": good, "misses": 1}, {"told": dict(unread, devices=[self.A]), "misses": 2},
                          {"told": unasked, "misses": 3}])
        # A look that failed in part is taken at once, with what it lacks from the look before: a list
        # that was just read shows, and the battery that was not keeps its last reading.
        listed = dict(self.A, charge=None, can=[], notifications={"count": 2, "list": [{"id": "n1"}]})
        partial = {"running": True, "error": "Call failed: Connection timed out", "devices": [listed]}
        mended = self.calls(["settle", good, partial, 0])[0]
        self.assertEqual((mended["misses"], mended["told"]["devices"][0]["charge"], mended["told"]["devices"][0]["can"],
                          mended["told"]["devices"][0]["notifications"]["count"]), (1, self.A["charge"], self.A["can"], 2))
        self.assertEqual(self.calls(["settle", good, partial, 2])[0], {"told": partial, "misses": 3})

    C = {"id": "ccc_3", "name": "Phone", "can": ["ring", "lock", "files", "media"], "media": TRACK,
         "notifications": {"count": 4, "list": [dict(NOTES[1]), dict(NOTES[2])]}}

    def test_the_tokens(self):
        self.assertEqual(self.calls(["noteMode", "list"], ["noteMode", None], ["noteMode", "count"], ["noteMode", False],
                                    ["noteMode", "none"], ["noteMode", "junk"]),
                         ["list", "list", "count", "none", "none", "list"])
        self.assertEqual(self.calls(["rows", 3], ["rows", None], ["rows", 0], ["rows", 2.5], ["rows", "7"], ["rows", 99]),
                         [3, 5, 5, 5, 7, 5])

    def test_the_texts_are_asked_for_only_while_the_card_is_open_in_list_mode(self):
        self.assertEqual(self.calls(["noteArgument", "list", True, 3], ["noteArgument", "list", False, 3],
                                    ["noteArgument", "count", True, 3], ["noteArgument", "none", True, 3],
                                    ["noteArgument", "list", True, None]),
                         ["3", "count", "count", "none", "5"])

    def test_the_count_the_tally_and_the_rest(self):
        counted = dict(self.A, notifications={"count": 2, "list": None})
        none = dict(self.A, notifications={"count": 0, "list": []})
        self.assertEqual(self.calls(["waiting", self.C], ["waiting", counted], ["waiting", self.A], ["waiting", None],
                                    ["tally", self.C, "\u2022"], ["tally", none, "\u2022"], ["tally", self.A, "\u2022"],
                                    ["rest", self.C], ["rest", counted], ["rest", none],
                                    ["notes", dict(self.A, notifications={"count": -1})]),
                         [4, 2, -1, -1, "\u20224", "", "", 2, 0, 0, None])

    def test_a_notification_s_words(self):
        self.assertEqual(self.calls(["noteText", NOTES[0]], ["noteText", dict(NOTES[0], text="")],
                                    ["noteText", dict(NOTES[0], title="")], ["noteText", None]),
                         ["Sam: Lunch at noon?", "Sam", "Lunch at noon?", ""])

    def test_what_is_allowed(self):
        quiet = dict(self.C, media=None)
        counted = dict(self.C, notifications={"count": 4, "list": None})
        self.assertEqual(self.calls(["allows", self.C, "lock"], ["allows", self.A, "lock"], ["allows", self.C, "mount"],
                                    ["allows", self.A, "mount"], ["allows", self.C, "play"], ["allows", quiet, "next"],
                                    ["allows", self.C, "dismiss", "7"], ["allows", self.C, "dismiss", "12"],
                                    ["allows", self.C, "dismiss", "99"], ["allows", counted, "dismiss", "99"],
                                    ["allows", self.A, "dismiss", "7"], ["allows", self.C, "ring"], ["allows", self.C, "files"],
                                    ["playing", self.C], ["playing", quiet], ["playing", dict(self.C, media={"player": ""})]),
                         [True, False, True, False, True, False, True, False, False, True, False, True, False,
                          TRACK, None, None])

    def test_the_address_of_a_mount_point(self):
        self.assertEqual(self.calls(["fileUrl", "/run/user/1000/phone_0001"], ["fileUrl", "/media/My Phone#1"],
                                    ["fileUrl", "relative"], ["fileUrl", None]),
                         ["file:///run/user/1000/phone_0001", "file:///media/My%20Phone%231", "", ""])



class TheBlockLooksAgain(unittest.TestCase):
    """That the parts are joined; what only a running frame shows was tried in a hidden session."""

    def test_two_more_looks_follow_an_action_since_the_phone_reports_its_new_state_late(self):
        block = (Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "Phone.qml").read_text(encoding="utf-8")
        self.assertRegex(block, r"forget\.restart\(\);\n\s+root\.refresh\(\);\n\s+soon\.restart\(\);\n\s+later\.restart\(\);")
        for name, wait in (("soon", 1200), ("later", 3500)):
            self.assertRegex(block, r"id: %s\n\n\s+interval: %d\n\s+onTriggered: root\.refresh\(\)" % (name, wait))


if __name__ == "__main__":
    unittest.main()
