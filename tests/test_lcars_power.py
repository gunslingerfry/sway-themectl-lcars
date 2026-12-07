"""Power helper tests: lcars/bin/lcars-power against a made-up /sys/class/power_supply.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

Each test builds a small tree of files as the kernel lays them out and reads it with --root.
The figures are those of a real laptop battery; nothing of the machine the tests run on is read.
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
SCRIPT = ROOT / "lcars" / "bin" / "lcars-power"

BATTERY = {"type": "Battery", "status": "Full", "technology": "Li-poly", "cycle_count": "0", "voltage_min_design": "7600000",
           "voltage_now": "7644000", "charge_full_design": "6707000", "charge_full": "2614000", "charge_now": "2614000",
           "capacity": "100", "model_name": "CELLPACK 4S", "manufacturer": "ACME", "serial_number": "SECRET-1234",
           "charge_control_start_threshold": "50", "charge_control_end_threshold": "90"}
MAINS = {"type": "Mains", "online": "1"}
USB_IDLE = {"type": "USB", "online": "0", "voltage_now": "5000000", "current_max": "0"}
USB_FEEDING = {"type": "USB", "online": "1", "voltage_now": "19500000", "current_max": "6660000"}


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class LcarsPower(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-power-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.sys = self.tmp / "power_supply"
        self.sys.mkdir()

    def supply(self, name, files):
        (self.sys / name).mkdir()
        for key, value in files.items():
            (self.sys / name / key).write_text(value + "\n")

    def run_script(self, *args):
        run = subprocess.run([sys.executable, "-I", str(SCRIPT), "--root", str(self.sys), *args], capture_output=True,
                             text=True, timeout=30)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip() else None), run.stdout + run.stderr

    def test_a_laptop_battery_that_counts_charge_and_not_energy(self):
        self.supply("AC", MAINS)
        self.supply("BAT0", BATTERY)
        self.supply("ucsi-source-psy-USBC000:001", USB_IDLE)
        self.supply("ucsi-source-psy-USBC000:002", USB_FEEDING)
        status, told, raw = self.run_script("BAT0")
        self.assertEqual(status, 0)
        self.assertEqual(told, {
            "battery": "BAT0", "voltage": 7.64, "cycles": 0, "design_wh": 50.97, "full_wh": 19.87, "technology": "Li-poly",
            "model": "CELLPACK 4S", "maker": "ACME", "start": 50, "stop": 90,
            "supplies": [{"name": "AC", "kind": "mains", "watts": 0},
                         {"name": "ucsi-source-psy-USBC000:002", "kind": "usb", "watts": 130}]})
        self.assertNotIn("SECRET", raw)

    def test_with_no_name_it_takes_the_system_battery_and_not_a_mouse(self):
        self.supply("hid-mouse-battery", {"type": "Battery", "scope": "Device", "capacity": "80"})
        self.supply("BAT1", BATTERY)
        self.assertEqual(self.run_script()[1]["battery"], "BAT1")

    def test_two_batteries_are_told_as_one(self):
        inner = {"type": "Battery", "energy_full_design": "23400000", "energy_full": "20100000", "voltage_now": "11850000",
                 "cycle_count": "212", "technology": "Li-ion", "model_name": "INNER", "manufacturer": "ACME",
                 "charge_control_start_threshold": "75", "charge_control_end_threshold": "80"}
        outer = dict(inner, energy_full_design="72000000", energy_full="65300000", voltage_now="12100000", cycle_count="97",
                     model_name="OUTER")
        self.supply("BAT0", inner)
        self.supply("BAT1", outer)
        self.supply("AC", MAINS)
        told = self.run_script()[1]
        self.assertEqual(told, {
            "battery": "BAT0+BAT1", "voltage": 0, "cycles": 0, "design_wh": 95.4, "full_wh": 85.4, "technology": "Li-ion",
            "model": "", "maker": "ACME", "start": 75, "stop": 80, "supplies": [{"name": "AC", "kind": "mains", "watts": 0}]})
        self.assertEqual(self.run_script("BAT1")[1]["model"], "OUTER")

    def test_a_battery_that_counts_energy(self):
        self.supply("BAT0", {"type": "Battery", "energy_full_design": "57000000", "energy_full": "49500000",
                             "voltage_now": "11850000", "cycle_count": "212", "technology": "Li-ion"})
        told = self.run_script("BAT0")[1]
        self.assertEqual((told["design_wh"], told["full_wh"], told["voltage"], told["cycles"]), (57.0, 49.5, 11.85, 212))
        self.assertEqual((told["start"], told["stop"], told["model"], told["supplies"]), (0, 0, "", []))

    def test_a_machine_with_no_battery_still_tells_what_feeds_it(self):
        self.supply("AC", MAINS)
        self.supply("hid-mouse-battery", {"type": "Battery", "scope": "Device"})
        for args in ((), ("BAT0",), ("hid-mouse-battery",), ("AC",), ("../power_supply/AC",), (".",)):
            with self.subTest(args=args):
                status, told, _ = self.run_script(*args)
                self.assertEqual((status, told["battery"], told["voltage"], told["supplies"]),
                                 (0, "", 0, [{"name": "AC", "kind": "mains", "watts": 0}]))

    def test_no_power_supply_directory_at_all(self):
        self.sys.rmdir()
        status, told, _ = self.run_script()
        self.assertEqual((status, told["battery"], told["supplies"]), (0, "", []))

    def test_files_that_do_not_hold_a_number_count_as_nothing(self):
        self.supply("BAT0", {"type": "Battery", "voltage_now": "garbage", "cycle_count": "", "charge_full": "x",
                             "charge_control_end_threshold": "n/a"})
        told = self.run_script("BAT0")[1]
        self.assertEqual((told["voltage"], told["cycles"], told["full_wh"], told["stop"]), (0, 0, 0, 0))

    def test_an_option_or_a_second_name_is_a_usage_error(self):
        for args in (("--help",), ("BAT0", "BAT1"), ("-x",)):
            with self.subTest(args=args):
                run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], capture_output=True, text=True, timeout=30)
                self.assertEqual((run.returncode, run.stdout), (2, ""))
                self.assertIn("Usage: lcars-power", run.stderr)


if __name__ == "__main__":
    unittest.main()
