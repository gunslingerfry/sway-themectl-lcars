"""Lock script tests: lcars/bin/lcars-lock.sh with stand-ins for Quickshell, swaylock, and notify-send.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests

Nothing here locks anything. The script runs on a PATH that holds only the stand-ins, each of
which writes its arguments to a file. Skipped with a message when bash is missing.
"""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-lock.sh"
BASH = shutil.which("bash")
REAL = ("dirname", "readlink", "cat", "rm")     # what the script and the stand-ins run for real

# Stands in for bin/session-process: a swaylock is running when the file `swaylock-running` is
# there, and the Quickshell lock has a process once the stand-in qs was started.
SESSION_PROCESS = """#!/bin/sh
if [ "$2" = -x ] && [ -e "$STATE/swaylock-running" ]; then echo 999; fi
if [ "$2" = -f ] && [ -e "$STATE/qs-started" ]; then echo 4242; fi
exit 0
"""
# `qs -c ...` starts the lock, or fails with $QS_START_FAILS set. `qs ipc ... secure` prints what
# the file `secure` holds. `qs kill` stops the lock.
QS = """#!/bin/sh
echo "qs $*" >> "$STATE/calls"
case "$1" in
    -c)
        if [ -n "${QS_START_FAILS:-}" ]; then exit 1; fi
        : > "$STATE/qs-started" ;;
    ipc) cat "$STATE/secure" 2> /dev/null ;;
    kill) rm -f "$STATE/qs-started" ;;
esac
exit 0
"""
RECORDS_ITS_CALL = """#!/bin/sh
echo "${0##*/} $*" >> "$STATE/calls"
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


@unittest.skipIf(not BASH, "not installed: bash")
class LockScript(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-lock-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.state = self.tmp / "state"
        self.path = self.tmp / "path"
        self.home = self.tmp / "home"
        for directory in (self.state, self.path, self.home, self.tmp / "bin"):
            directory.mkdir()
        shutil.copy(SCRIPT, self.tmp / "bin" / "lcars-lock.sh")
        self.program(self.tmp / "bin" / "session-process", SESSION_PROCESS)
        self.program(self.path / "qs", QS)
        self.program(self.path / "sleep", "#!/bin/sh\n")      # the wait for the lock takes no time
        for name in ("swaylock", "notify-send"):
            self.program(self.path / name, RECORDS_ITS_CALL)
        for name in REAL:
            (self.path / name).symlink_to(shutil.which(name))
        self.pam = self.tmp / "pam-swaylock"
        self.pam.write_text("auth include login\n")

    @staticmethod
    def program(path, text):
        path.write_text(text)
        path.chmod(0o755)

    def lock(self, **env):
        """Run the script once. Returns (exit status, stderr, the stand-ins' calls)."""
        run = subprocess.run(
            [BASH, str(self.tmp / "bin" / "lcars-lock.sh")], capture_output=True, text=True, timeout=30,
            env={"PATH": str(self.path), "HOME": str(self.home), "STATE": str(self.state),
                 "LCARS_PAM_SERVICE": str(self.pam), **env})
        calls = self.state / "calls"
        return run.returncode, run.stderr, calls.read_text().splitlines() if calls.exists() else []

    def started(self, calls, program):
        return [call for call in calls if call.split()[0] == program and "ipc" not in call and "kill" not in call]

    def test_a_secure_quickshell_lock_is_the_lock(self):
        (self.state / "secure").write_text("true\n")
        status, _, calls = self.lock()
        self.assertEqual(status, 0)
        self.assertEqual(self.started(calls, "qs"), ["qs -c lcars-lock -n -d"])
        self.assertEqual(self.started(calls, "swaylock"), [])

    def test_a_lock_already_up_and_secure_is_left_alone(self):
        (self.state / "qs-started").touch()
        (self.state / "secure").write_text("true\n")
        status, _, calls = self.lock()
        self.assertEqual(status, 0)
        self.assertEqual(self.started(calls, "qs"), [])

    def test_a_swaylock_already_running_is_the_lock_and_nothing_is_started(self):
        (self.state / "swaylock-running").touch()
        status, _, calls = self.lock()
        self.assertEqual((status, calls), (0, []))

    def test_without_the_pam_service_nothing_locks_and_it_says_so(self):
        self.pam.unlink()
        status, stderr, calls = self.lock()
        self.assertEqual(status, 1)
        self.assertIn("The session is not locked", stderr)
        self.assertIn(str(self.pam), stderr)
        self.assertEqual(self.started(calls, "qs") + self.started(calls, "swaylock"), [])
        self.assertEqual(len(self.started(calls, "notify-send")), 1)
        self.assertIn("-u critical", calls[0])

    def test_without_the_pam_service_or_notify_send_it_still_exits_1(self):
        self.pam.unlink()
        (self.path / "notify-send").unlink()
        status, stderr, calls = self.lock()
        self.assertEqual((status, calls), (1, []))
        self.assertIn("The session is not locked", stderr)
        self.assertNotIn("not found", stderr)

    def test_a_quickshell_lock_that_does_not_start_hands_over_to_swaylock(self):
        status, stderr, calls = self.lock(QS_START_FAILS="1")
        self.assertEqual(status, 0)
        self.assertIn("falling back to swaylock", stderr)
        self.assertEqual(self.started(calls, "swaylock"), ["swaylock -f"])

    def test_a_quickshell_lock_that_is_not_secure_is_stopped_for_swaylock(self):
        (self.state / "secure").write_text("false\n")
        status, _, calls = self.lock()
        self.assertEqual(status, 0)
        self.assertIn("qs kill --pid 4242", calls)
        self.assertEqual(self.started(calls, "swaylock"), ["swaylock -f"])
        self.assertLess(calls.index("qs kill --pid 4242"), calls.index("swaylock -f"))

    def test_swaylock_gets_its_configuration_when_there_is_one(self):
        config = self.home / ".config" / "swaylock" / "config"
        config.parent.mkdir(parents=True)
        config.write_text("color=000000\n")
        _, _, calls = self.lock(QS_START_FAILS="1")
        self.assertEqual(self.started(calls, "swaylock"), [f"swaylock -f -C {config}"])

    def test_a_lock_that_is_not_secure_is_left_running_when_no_swaylock_can_take_over(self):
        (self.path / "swaylock").unlink()
        (self.state / "secure").write_text("false\n")
        status, stderr, calls = self.lock()
        self.assertEqual(status, 1)
        self.assertIn("The session may not be locked", stderr)
        self.assertIn("swaylock is not installed", stderr)
        self.assertNotIn("qs kill --pid 4242", calls)
        self.assertTrue((self.state / "qs-started").exists())
        self.assertEqual(len(self.started(calls, "notify-send")), 1)

    def test_a_lock_that_does_not_start_with_no_swaylock_says_the_session_is_not_locked(self):
        (self.path / "swaylock").unlink()
        status, stderr, calls = self.lock(QS_START_FAILS="1")
        self.assertEqual(status, 1)
        self.assertIn("The session is not locked", stderr)
        self.assertIn("swaylock is not installed", stderr)
        self.assertEqual(len(self.started(calls, "notify-send")), 1)


if __name__ == "__main__":
    unittest.main()
