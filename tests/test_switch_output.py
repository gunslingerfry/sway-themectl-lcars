"""Output switch tests: lcars/bin/switch-output.sh against stand-ins for pactl and wpctl.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
No real output is read or changed: PATH holds the stand-ins and the text tools the script uses.
"""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "lcars" / "bin" / "switch-output.sh"
BASH = shutil.which("bash")

# Notes its arguments in $FAKE/calls, then prints $FAKE/<name> <arguments>, or fails without that file.
STAND_IN = f"""#!{BASH}
name=${{0##*/}}
printf '%s %s\\n' "$name" "$*" >> "$FAKE/calls"
case $1 in set-*|move-*) exit 0 ;; esac
[[ -f "$FAKE/$name $*" ]] && cat "$FAKE/$name $*"
"""

STREAMS = """Sink Input #10
\tSink: 1
\tProperties:
\t\tapplication.name = "Browser"

Sink Input #11
\tSink: 1
\tProperties:
\t\tnode.link-group = "combine-sink-1-1"
\t\tnode.name = "output.both_dac"

Sink Input #12
\tSink: 2
\tProperties:
\t\tapplication.name = "Player"
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class SwitchOutput(unittest.TestCase):
    def setUp(self):
        holder = tempfile.TemporaryDirectory()
        self.addCleanup(holder.cleanup)
        self.fake = Path(holder.name)
        self.bin = self.fake / "bin"
        self.bin.mkdir()
        for tool in ("awk", "cat", "cut", "grep", "sed"):
            (self.bin / tool).symlink_to(shutil.which(tool))

    def stand_in(self, name, answers):
        path = self.bin / name
        path.write_text(STAND_IN)
        path.chmod(0o755)
        for arguments, text in answers.items():
            (self.fake / f"{name} {arguments}").write_text(text)

    def pactl(self, default, sinks=("dac", "headset", "both")):
        self.stand_in("pactl", {
            "list short sinks": "".join(f"{n}\t{s}\tPipeWire\tIDLE\n" for n, s in enumerate(sinks)),
            "info": f"Server Name: PulseAudio\nDefault Sink: {default}\n",
            "list sink-inputs": STREAMS,
        })

    def wpctl(self):
        self.stand_in("wpctl", {
            "list audio sinks": "60\tdac\taudio/sink\t*\n61\theadset\taudio/sink\t \n",
            "inspect @DEFAULT_AUDIO_SINK@": "id 60, type PipeWire:Interface:Node\n",
        })

    def changes(self):
        """What the script asked to change, in order."""
        subprocess.run([BASH, str(SCRIPT)], check=True, env={"PATH": str(self.bin), "FAKE": str(self.fake)})
        calls = self.fake / "calls"
        lines = calls.read_text().splitlines() if calls.exists() else []
        return [line for line in lines if line.split()[1].startswith(("set-", "move-"))]

    def test_reaches_a_combined_output_and_leaves_its_own_streams(self):
        self.pactl("headset")
        self.wpctl()
        self.assertEqual(self.changes(), [
            "pactl set-default-sink both", "pactl move-sink-input 10 both", "pactl move-sink-input 12 both"])

    def test_the_first_follows_the_last(self):
        self.pactl("both")
        self.assertEqual(self.changes()[0], "pactl set-default-sink dac")

    def test_an_unknown_default_gives_the_first(self):
        self.pactl("gone")
        self.assertEqual(self.changes()[0], "pactl set-default-sink dac")

    def test_one_output_changes_nothing(self):
        self.pactl("dac", ["dac"])
        self.assertEqual(self.changes(), [])

    def test_wpctl_alone(self):
        self.wpctl()
        self.assertEqual(self.changes(), ["wpctl set-default 61"])

    def test_wpctl_when_pactl_cannot_connect(self):
        self.stand_in("pactl", {})
        self.wpctl()
        self.assertEqual(self.changes(), ["wpctl set-default 61"])

    def test_neither_tool(self):
        self.assertEqual(self.changes(), [])


if __name__ == "__main__":
    unittest.main()
