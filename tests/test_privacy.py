"""Privacy block tests: which PipeWire captures Modules/Privacy.js counts as the microphone, a camera, or the screen, run with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Skipped when node is not installed. The nodes are pw-dump's, cut down to the properties that matter;
those marked "seen" were taken from a desktop's graph or from a private PipeWire, with names made neutral.
"""

import json
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
PRIVACY = Path(__file__).resolve().parents[1] / "lcars" / "quickshell" / "lcars" / "Modules" / "Privacy.js"
NODE = shutil.which("node")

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


def node(id, **properties):
    return {"id": id, "properties": {key.replace("_", "."): value for key, value in properties.items()}}


# Seen: a USB headset's microphone and a USB camera.
MIC = node(62, media_class="Audio/Source", device_api="alsa", node_name="alsa_input.usb-Headset-00.mono-fallback")
CAMERA = node(92, media_class="Video/Source", device_api="v4l2", media_role="Camera", node_name="v4l2_input.usb-Camera-00.video0")
# Seen: an output, and cava reading its monitor for a spectrum. cava's node has no application.name.
SINK = node(60, media_class="Audio/Sink", device_api="alsa", node_name="alsa_output.usb-DAC-01.iec958-stereo")
CAVA = node(116, media_class="Stream/Input/Audio", media_name="cava", node_name="cava", stream_capture_sink=True)
# Seen in a private PipeWire: a virtual source, and pw-record reading it.
VIRTUAL = node(33, media_class="Audio/Source/Virtual", node_name="lcars-test-mic", factory_name="support.null-audio-sink")
RECORD = node(48, media_class="Stream/Input/Audio", application_name="pw-record", node_name="pw-record", media_name="/dev/null")
# Seen in a private PipeWire: GStreamer's pipewiresink offering a camera-like node and a portal-like
# one, and pipewiresrc reading each. pipewiresrc's stream does not say it is video.
FAKE_CAMERA = node(49, media_class="Video/Source", media_role="Camera", node_name="fake-cam", media_name="fakecam")
FAKE_PORTAL = node(55, media_class="Video/Source", node_name="xdpw_stream", media_name="xdg-desktop-portal-wlr")
GST_CALL = node(60, media_class="Stream/Input/Unknown", node_name="videocall", media_name="videocall")
GST_OBS = node(63, media_class="Stream/Input/Unknown", node_name="obs", media_name="obs")
# Made up from what the programs set: a browser through pipewire-pulse, a call program, a
# libcamera camera, and a screencast portal's node.
BROWSER = node(120, media_class="Stream/Input/Audio", application_name="Firefox", application_process_binary="firefox", node_name="Firefox")
CALL = node(121, media_class="Stream/Input/Video", application_process_binary="zoom", node_name="zoom-video")
LIBCAMERA = node(93, media_class="Video/Source", device_api="libcamera", node_name="libcamera_input._base_soc_i2c0_ov5647")
PORTAL = node(130, media_class="Video/Source", node_name="xdpw_stream", application_name="xdg-desktop-portal-wlr")
OBS = node(131, media_class="Stream/Input/Video", application_name="OBS Studio", application_process_binary="obs", node_name="OBS")
PLAYER = node(140, media_class="Stream/Output/Audio", application_name="mpv", node_name="mpv")


def link(source, target, active=True):
    return {"source": source["id"], "target": target["id"], "active": active}


@unittest.skipUnless(NODE, "node is not installed")
class Privacy(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(PRIVACY)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def uses(self, nodes, links):
        return self.calls(["uses", nodes, links])[0]

    def test_nothing_linked_is_nothing_in_use(self):
        self.assertEqual(self.uses([MIC, CAMERA, SINK], []), [])

    def test_a_spectrum_of_the_output_is_not_the_microphone(self):
        self.assertEqual(self.uses([SINK, CAVA], [link(SINK, CAVA), link(SINK, CAVA)]), [])

    def test_a_monitor_capture_is_left_out_by_the_stream_flag_alone(self):
        flagged = node(117, media_class="Stream/Input/Audio", node_name="visualiser", stream_capture_sink="true")
        self.assertEqual(self.uses([MIC, flagged], [link(MIC, flagged)]), [])

    def test_a_recording_of_a_source_is_the_microphone(self):
        self.assertEqual(self.uses([VIRTUAL, RECORD], [link(VIRTUAL, RECORD)]), [{"kind": "mic", "programs": ["pw-record"]}])
        self.assertEqual(self.uses([MIC, BROWSER], [link(MIC, BROWSER)]), [{"kind": "mic", "programs": ["Firefox"]}])

    def test_a_device_that_is_source_and_sink_in_one_is_a_microphone_too(self):
        headset = node(70, media_class="Audio/Duplex", device_api="bluez5", node_name="bluez_card.headset")
        self.assertEqual(self.uses([headset, BROWSER], [link(headset, BROWSER)]), [{"kind": "mic", "programs": ["Firefox"]}])
        flagged = node(118, media_class="Stream/Input/Audio", node_name="visualiser", stream_capture_sink="true")
        self.assertEqual(self.uses([headset, flagged], [link(headset, flagged)]), [])

    def test_a_capture_of_another_program_is_not_the_microphone(self):
        self.assertEqual(self.uses([PLAYER, BROWSER], [link(PLAYER, BROWSER)]), [])

    def test_a_link_with_no_data_flowing_counts_for_nothing(self):
        self.assertEqual(self.uses([MIC, BROWSER], [link(MIC, BROWSER, active=False)]), [])

    def test_cameras_say_what_they_are(self):
        self.assertEqual(self.uses([CAMERA, CALL], [link(CAMERA, CALL)]), [{"kind": "camera", "programs": ["zoom"]}])
        self.assertEqual(self.uses([LIBCAMERA, CALL], [link(LIBCAMERA, CALL)]), [{"kind": "camera", "programs": ["zoom"]}])

    def test_other_video_is_the_screen(self):
        self.assertEqual(self.uses([PORTAL, OBS], [link(PORTAL, OBS)]), [{"kind": "screen", "programs": ["OBS Studio"]}])
        unknown = node(132, media_class="Stream/Output/Video", node_name="gnome-shell-screencast")
        self.assertEqual(self.uses([unknown, OBS], [link(unknown, OBS)]), [{"kind": "screen", "programs": ["OBS Studio"]}])

    def test_the_source_tells_video_when_the_stream_does_not(self):
        self.assertEqual(self.uses([FAKE_CAMERA, FAKE_PORTAL, GST_CALL, GST_OBS], [link(FAKE_CAMERA, GST_CALL), link(FAKE_PORTAL, GST_OBS)]),
                         [{"kind": "camera", "programs": ["videocall"]}, {"kind": "screen", "programs": ["obs"]}])

    def test_only_a_program_capturing_counts(self):
        player = node(141, media_class="Stream/Output/Audio", application_name="mpv")
        self.assertEqual(self.uses([MIC, player], [link(MIC, player)]), [])
        self.assertEqual(self.uses([CAMERA, SINK], [link(CAMERA, SINK)]), [])

    def test_a_program_is_named_by_its_name_then_its_binary_then_its_node(self):
        bare = node(122, media_class="Stream/Input/Audio", node_name="arecord-node")
        self.assertEqual(self.calls(["program", BROWSER], ["program", CALL], ["program", bare], ["program", node(1)]),
                         ["Firefox", "zoom", "arecord-node", ""])

    def test_kinds_come_in_order_and_programs_once_each(self):
        second = node(123, media_class="Stream/Input/Audio", application_name="Firefox")
        used = self.uses([MIC, VIRTUAL, BROWSER, second, RECORD, PORTAL, OBS, CAMERA, CALL],
                         [link(PORTAL, OBS), link(CAMERA, CALL), link(MIC, BROWSER), link(VIRTUAL, second), link(MIC, RECORD), link(MIC, RECORD)])
        self.assertEqual(used, [{"kind": "mic", "programs": ["Firefox", "pw-record"]},
                                {"kind": "camera", "programs": ["zoom"]},
                                {"kind": "screen", "programs": ["OBS Studio"]}])

    def test_a_link_to_a_node_not_given_counts_for_nothing(self):
        self.assertEqual(self.uses([BROWSER], [link(MIC, BROWSER)]), [])
        self.assertEqual(self.uses([CAMERA], [link(CAMERA, CALL)]), [])

    def test_the_text_leads_each_line_with_its_kind_only_among_several(self):
        words = {"mic": "Mic", "camera": "Cam", "screen": "Screen"}
        one, two = self.calls(["describe", [{"kind": "mic", "programs": ["Firefox", "pw-record"]}], words],
                              ["describe", [{"kind": "mic", "programs": ["Firefox"]}, {"kind": "screen", "programs": ["OBS Studio"]}], words])
        self.assertEqual(one, {"value": "Mic", "details": ["Firefox, pw-record"]})
        self.assertEqual(two, {"value": "Mic Screen", "details": ["Mic Firefox", "Screen OBS Studio"]})


if __name__ == "__main__":
    unittest.main()
