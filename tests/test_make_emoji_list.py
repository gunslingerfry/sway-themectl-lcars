"""Emoji list tests: tools/make-emoji-list against a small emoji-test.txt, and the list the set ships.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
"""

import importlib.machinery
import importlib.util
import shutil
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / "tools" / "make-emoji-list"
SHIPPED = ROOT / "lcars" / "emoji" / "emoji.tsv"

SAMPLE = """\
# emoji-test.txt
# Date: 2026-04-30, 22:40:18 GMT
# Version: 18.0
# group: Smileys & Emotion
# subgroup: face-smiling
1F600                                                  ; fully-qualified     # \U0001F600 E1.0 grinning face
263A FE0F                                              ; fully-qualified     # ☺️ E0.6 smiling face
263A                                                   ; unqualified         # ☺ E0.6 smiling face
# group: People & Body
1F44D 1F3FD                                            ; fully-qualified     # \U0001F44D\U0001F3FD E1.0 thumbs up: medium skin tone
1F3FB                                                  ; component           # \U0001F3FB E1.0 light skin tone
# group: Flags
1F1EC 1F1E7                                            ; fully-qualified     # \U0001F1EC\U0001F1E7 E2.0 flag: United Kingdom
"""


def load_tool():
    """The tool as a module: it has no .py suffix, so it is loaded by path."""
    loader = importlib.machinery.SourceFileLoader("make_emoji_list", str(TOOL))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("make_emoji_list", loader))
    loader.exec_module(module)
    return module


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


class MakeEmojiList(unittest.TestCase):
    def setUp(self):
        self.lines = list(load_tool().convert(SAMPLE.splitlines(keepends=True)))
        self.rows = [line.split("\t") for line in self.lines if not line.startswith("# ")]

    def test_keeps_only_fully_qualified_emoji_in_order(self):
        self.assertEqual([row[1] for row in self.rows],
                         ["grinning face", "smiling face", "thumbs up: medium skin tone", "flag: United Kingdom"])

    def test_emoji_are_built_from_every_code_point(self):
        self.assertEqual(self.rows[0][0], "\U0001F600")
        self.assertEqual(self.rows[1][0], "☺️")
        self.assertEqual(self.rows[2][0], "\U0001F44D\U0001F3FD")
        self.assertEqual(self.rows[3][0], "\U0001F1EC\U0001F1E7")

    def test_each_emoji_carries_its_group(self):
        self.assertEqual([row[2] for row in self.rows], ["Smileys & Emotion", "Smileys & Emotion", "People & Body", "Flags"])

    def test_header_names_the_version_the_date_and_the_licence(self):
        header = [line for line in self.lines if line.startswith("# ")]
        self.assertIn("18.0", header[0])
        self.assertIn("2026-04-30", header[0])
        self.assertTrue(any("Unicode License V3" in line for line in header))

    def test_a_file_with_no_version_still_converts(self):
        lines = list(load_tool().convert(["1F600 ; fully-qualified # \U0001F600 E1.0 grinning face\n"]))
        self.assertIn("unknown version", lines[0])
        self.assertEqual(lines[-1], "\U0001F600\tgrinning face\t")


class ShippedList(unittest.TestCase):
    def setUp(self):
        self.rows = [line.split("\t") for line in SHIPPED.read_text(encoding="utf-8").splitlines() if line and not line.startswith("# ")]

    def test_every_line_has_an_emoji_a_name_and_a_group(self):
        self.assertGreater(len(self.rows), 3000)
        for row in self.rows:
            self.assertEqual(len(row), 3, row)
            self.assertTrue(all(row), row)

    def test_the_keycap_hash_emoji_is_a_row_and_not_a_comment(self):
        """Its line starts with a hash, which only "# " marks as a comment."""
        self.assertIn(["#\uFE0F\u20E3", "keycap: #", "Symbols"], self.rows)

    def test_the_licence_ships_beside_it(self):
        self.assertIn("UNICODE LICENSE V3", (SHIPPED.parent / "LICENSE-UNICODE.txt").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
