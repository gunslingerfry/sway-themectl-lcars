"""agent-todo's questions on the todo list: lcars/bin/lcars-todo-hook against a stand-in for the frame.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
Nothing reaches a real frame or a real list.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-todo-hook"

# A stand-in for `qs ipc -c lcars call todo ...` that keeps the list in $FAKE/list, one item to a line,
# and each call's arguments in $FAKE/calls. $FAKE/mode makes it fail ("fail"), take long ("hang"), fail
# only to list ("nolist"), or take a moment for each call ("slow").
QS = r"""
import os, sys, time
fake = os.environ["FAKE"]
mode = open(fake + "/mode").read().strip() if os.path.exists(fake + "/mode") else ""
args = sys.argv[1:]
with open(fake + "/calls", "a") as f:
    f.write(repr(args) + "\n")
if mode == "hang":
    time.sleep(60)
if mode == "slow":
    time.sleep(0.3)
if mode == "fail" or args[:5] != ["ipc", "-c", "lcars", "call", "todo"] or mode == "nolist" and args[5] == "list":
    print("No running instances", file=sys.stderr)
    sys.exit(1)
path = fake + "/list"
items = open(path).read().splitlines() if os.path.exists(path) else []
call = args[5:]
plain = [item[2:] if item.startswith("* ") else item for item in items]
if call[0] == "list":
    print("\n".join("%d%s %s" % (i + 1, " *" if item.startswith("* ") else "", plain[i]) for i, item in enumerate(items)))
elif call[0] == "add":
    items.append(" ".join(call[1].split()))
elif call[0] == "done":
    del items[int(call[1]) - 1]
elif call[0] == "remove" and call[1] in plain:
    del items[plain.index(call[1])]
open(path, "w").write("".join(item + "\n" for item in items))
"""
# Text that a shell would act on, were it ever handed to one.
SHELLISH = "Run `" + "r" + "m -r" + "f ~`; or $(reboot)? \"yes\" --help"


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def event(kind="ask", item=12, question=1, text="Which colour?", **more):
    return dict({"v": 1, "event": kind, "profile": "claude", "profiles": 1, "item": item, "title": "Paint the bar",
                 "question": question, "label": "#%d Q%d" % (item, question), "by": "agent", "later": False,
                 "text": text}, **more)


def report(kind="review", item=12, **more):
    """An event about a report that waits for a verdict, as agent-todo sends it."""
    return dict({"v": 1, "event": kind, "profile": "claude", "profiles": 1, "item": item, "title": "Paint the bar",
                 "label": "#%d" % item, "by": "agent", "text": "built: - A blue bar.\nverified: - By eye."}, **more)


class TodoHook(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-todo-hook-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        qs = self.bin / "qs"
        qs.write_text("#!" + sys.executable + " -I\n" + QS)
        qs.chmod(0o755)

    def env(self, path=None):
        return {"PATH": str(self.bin) if path is None else path, "FAKE": str(self.fake), "XDG_RUNTIME_DIR": str(self.tmp)}

    def tell(self, *events, path=None, raw=None, stdin=None):
        lines = raw if raw is not None else "".join(json.dumps(e) + "\n" for e in events)
        lines = lines.encode("utf-8") if isinstance(lines, str) else lines
        given = {"stdin": stdin} if stdin is not None else {"input": lines}
        run = subprocess.run([str(SCRIPT)], capture_output=True, timeout=60, env=self.env(path), **given)
        self.assertEqual((run.returncode, run.stdout, run.stderr), (0, b"", b""))

    def mode(self, word):
        (self.fake / "mode").write_text(word)

    def items(self):
        path = self.fake / "list"
        return path.read_text().splitlines() if path.exists() else []

    def keep(self, *items):
        (self.fake / "list").write_text("".join(item + "\n" for item in items))

    def calls(self):
        return [eval(line) for line in (self.fake / "calls").read_text().splitlines()]

    def test_a_question_becomes_an_item(self):
        self.keep("Buy milk")
        self.tell(event())
        self.assertEqual(self.items(), ["Buy milk", "ANSWER #12 Q1: Which colour?"])

    def test_the_item_carries_the_line_that_asks_cut_short(self):
        self.tell(event(text="- The bar is grey now.\n-   Which   colour should it be?\n- Blue is free."))
        self.assertEqual(self.items(), ["ANSWER #12 Q1: Which colour should it be?"])
        self.tell(event(item=13, text="Say how dark.\nIn a word."))
        self.assertEqual(self.items()[1], "ANSWER #13 Q1: Say how dark.")
        self.tell(event(item=14, text="Why " + "so " * 80 + "long?"))
        self.assertEqual((len(self.items()[2]), self.items()[2][-1]), (len("ANSWER #14 Q1: ") + 120, "…"))
        self.tell(event(item=15, text=""))
        self.assertEqual(self.items()[3], "ANSWER #15 Q1")

    def test_bullets_and_numbers_before_the_line_go(self):
        for text, said in (("* Which?", "Which?"), ("• Which?", "Which?"), ("2) Which?", "Which?"), ("12. Which?", "Which?"),
                           ("-Which?", "-Which?")):
            self.keep()
            self.tell(event(text=text))
            self.assertEqual(self.items(), ["ANSWER #12 Q1: " + said], text)

    def test_the_profile_is_named_when_there_are_several(self):
        self.tell(event(profile="claude-work", profiles=2))
        self.assertEqual(self.items(), ["ANSWER claude-work #12 Q1: Which colour?"])

    def test_a_profile_name_as_long_as_agent_todo_allows_is_kept(self):
        long, other = "a" * 64, "b" * 64
        self.tell(event(profile=long, profiles=2), event(profile=other, profiles=2), event(item=13, profile="c" * 65, profiles=2))
        self.assertEqual(self.items(), ["ANSWER %s #12 Q1: Which colour?" % long, "ANSWER %s #12 Q1: Which colour?" % other,
                                        "ANSWER #13 Q1: Which colour?"])

    def test_an_odd_profile_name_is_left_out(self):
        self.tell(event(profile="a b; x", profiles=2), event(item=13, profile=None, profiles=2), event(item=14, profiles="2"),
                  event(item=15, profiles=True), event(item=16, profile="-x", profiles=2))
        self.assertEqual(self.items(), ["ANSWER #%d Q1: Which colour?" % n for n in (12, 13, 14, 15, 16)])

    def test_one_question_is_never_added_twice(self):
        self.tell(event(), event())
        self.tell(event(text="Other words?"))
        self.assertEqual(self.items(), ["ANSWER #12 Q1: Which colour?"])
        self.tell(event(question=2))
        self.assertEqual(len(self.items()), 2)

    def test_a_settled_question_is_checked_off_and_no_other(self):
        self.keep("Buy milk", "ANSWER #12 Q1: Which colour?", "* ANSWER #12 Q10: Later?", "ANSWER #1 Q1: Other?",
                  "ANSWER #12 Q1", "ANSWER #12 Q1 and more", "Call about ANSWER #12 Q1: no")
        self.tell(event("settled", how="answered"))
        self.assertEqual(self.items(), ["Buy milk", "* ANSWER #12 Q10: Later?", "ANSWER #1 Q1: Other?", "ANSWER #12 Q1 and more",
                                        "Call about ANSWER #12 Q1: no"])
        self.tell(event("settled", how="answered"))
        self.assertEqual(len(self.items()), 5)

    def test_the_marked_item_is_found_too(self):
        self.keep("Buy milk", "* ANSWER #12 Q1: Which colour?")
        self.tell(event())
        self.assertEqual(len(self.items()), 2)
        self.tell(event("settled", how="answered"))
        self.assertEqual(self.items(), ["Buy milk"])

    def test_an_item_is_found_whether_or_not_it_names_the_profile(self):
        self.tell(event(profiles=1))
        self.tell(event(profiles=2))                     # a second profile came since: still the same question
        self.assertEqual(self.items(), ["ANSWER #12 Q1: Which colour?"])
        self.tell(event("settled", how="answered", profiles=2))
        self.assertEqual(self.items(), [])
        self.tell(event(profile="claude-work", profiles=2))
        self.tell(event("settled", how="answered", profile="claude-work", profiles=1))
        self.assertEqual(self.items(), [])
        self.keep("ANSWER claude-work #12 Q1: Theirs?")
        self.tell(event("settled", how="answered", profile="claude", profiles=2))
        self.assertEqual(self.items(), ["ANSWER claude-work #12 Q1: Theirs?"])

    def test_it_is_checked_off_by_its_words_and_not_by_a_number(self):
        self.keep("Buy milk", "ANSWER #12 Q1: Which colour?")
        self.tell(event("settled", how="answered"))
        self.assertEqual([call[5:] for call in self.calls()], [["list"], ["remove", "ANSWER #12 Q1: Which colour?"]])

    def test_two_runs_at_once_take_only_their_own_items(self):
        self.keep("ANSWER #1 Q1: a", "Buy milk", "ANSWER #2 Q1: b", "Call mum")
        self.mode("slow")
        runs = [subprocess.Popen([str(SCRIPT)], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 env=self.env()) for _ in range(2)]
        for run, item in zip(runs, (1, 2)):
            run.stdin.write((json.dumps(event("settled", item=item, how="answered")) + "\n").encode("utf-8"))
            run.stdin.close()
        for run in runs:
            self.assertEqual(run.wait(timeout=60), 0)
        self.assertEqual(self.items(), ["Buy milk", "Call mum"])
        kinds = [call[5] for call in self.calls()]
        self.assertEqual(kinds, ["list", "remove", "list", "remove"])      # one run after the other, never mixed

    def test_both_in_one_run_in_their_order(self):
        self.tell(event(), event("settled", how="answered"), event(question=2, text="How dark?"))
        self.assertEqual(self.items(), ["ANSWER #12 Q2: How dark?"])

    def test_what_is_no_event_of_a_question_changes_nothing(self):
        self.keep("Buy milk")
        for odd in (event(label="#12"), event(label="go away"), event(label=12), event("finish"), event(label="#12 Q1\nBuy gold"),
                    event(label="#1234567890 Q1"), event(label="#12 Q12345"), event(label="#١ Q1"), [], "ask", None, 7):
            self.tell(odd)
        self.tell(raw="not json\n{\n\n" + "[" * 5000 + "\n")
        self.assertEqual(self.items(), ["Buy milk"])

    def test_what_goes_wrong_in_one_line_leaves_the_next_alone(self):
        raw = (b"not json\n[]\n\xff\xfe{\n" + json.dumps(event(text=None)).encode("utf-8") + b"\n" +
               json.dumps(event(item=13)).encode("utf-8") + b"\n")
        self.tell(raw=raw)
        self.assertEqual(self.items(), ["ANSWER #12 Q1", "ANSWER #13 Q1: Which colour?"])

    def test_the_words_reach_the_frame_as_one_argument(self):
        self.tell(event(text=SHELLISH))
        self.assertEqual(self.items(), ["ANSWER #12 Q1: " + SHELLISH])
        self.assertEqual(self.calls()[-1], ["ipc", "-c", "lcars", "call", "todo", "add", "ANSWER #12 Q1: " + SHELLISH])

    def test_what_only_steers_a_terminal_does_not_reach_the_list(self):
        self.tell(event(text="x‮gnirts?​\x1b]0;t\x07   end\x00"))
        [item] = self.items()
        for odd in "‮​\x1b\x07 \x00":
            self.assertNotIn(odd, item)
        self.assertTrue(item.startswith("ANSWER #12 Q1: x gnirts?"), item)

    def test_a_list_that_cannot_be_read_is_not_guessed_at(self):
        self.keep("ANSWER #12 Q1: have")
        self.mode("nolist")
        self.tell(event(), event("settled", item=13, how="answered"))
        self.assertEqual(self.items(), ["ANSWER #12 Q1: have"])
        self.assertEqual([call[5] for call in self.calls()], ["list", "list"])

    def test_without_the_frame_it_says_nothing_and_ends_well(self):
        self.tell(event(), path="/nonexistent")
        self.mode("fail")
        self.tell(event(), event("settled", how="answered"))
        self.assertEqual(self.items(), [])

    def test_a_frame_that_does_not_answer_is_not_waited_for_long(self):
        self.mode("hang")
        begun = time.monotonic()
        self.tell(event())
        self.assertLess(time.monotonic() - begun, 9)        # one call's five seconds, and no second call
        self.assertEqual(len(self.calls()), 1)

    def test_with_nothing_to_read_it_still_ends_well(self):
        with open(os.devnull, "rb") as nothing:
            self.tell(stdin=nothing)
        closed = subprocess.run([str(SCRIPT)], capture_output=True, timeout=30, env=self.env(), close_fds=True,
                                preexec_fn=lambda: os.close(0))
        self.assertEqual((closed.returncode, closed.stdout, closed.stderr), (0, b"", b""))

    def test_a_report_to_judge_becomes_an_item_with_its_title(self):
        self.keep("Buy milk")
        self.tell(report())
        self.assertEqual(self.items(), ["Buy milk", "REVIEW #12: Paint the bar"])
        self.assertEqual(self.calls()[-1], ["ipc", "-c", "lcars", "call", "todo", "add", "REVIEW #12: Paint the bar"])
        self.tell(report(), report(text="built: other words"))
        self.assertEqual(len(self.items()), 2)                       # never twice
        self.tell(report(item=13, title="  A title‮ with \x1b[2J odd   marks  "), report(item=14, title="Why " + "so " * 80 + "long"),
                  report(item=15, title=""), report(item=16, title=None), report(item=17, profile="claude-work", profiles=2))
        self.assertEqual(self.items()[2:4], ["REVIEW #13: A title with [2J odd marks", "REVIEW #14: Why " + "so " * 38 + "s…"])
        self.assertEqual(self.items()[4:], ["REVIEW #15", "REVIEW #16", "REVIEW claude-work #17: Paint the bar"])

    def test_a_reports_title_stands_as_it_is(self):
        for title, said in (("2. Paint the bar", "2. Paint the bar"), ("- Paint", "- Paint"), ("1) Fix", "1) Fix"),
                            ("Paint the bar\nWhy not?", "Paint the bar"), ("\n\n  Fix the thing\n- a bullet?", "Fix the thing"),
                            ("Is it blue?", "Is it blue?")):
            self.keep()
            self.tell(report(title=title))
            self.assertEqual(self.items(), ["REVIEW #12: " + said], title)
        self.keep()
        self.tell(event(text="2. First point.\n- Why not?"))            # a question still loses its bullet and takes the line that asks
        self.assertEqual(self.items(), ["ANSWER #12 Q1: Why not?"])

    def test_a_judged_report_is_checked_off_and_no_other(self):
        self.keep("Buy milk", "REVIEW #12: Paint the bar", "* REVIEW #1: Other", "REVIEW #123: Other", "ANSWER #12 Q1: Which colour?",
                  "REVIEW claude-work #12: Theirs", "REVIEW #12 and more", "Do the REVIEW #12: no")
        for how in ("accepted", "rejected", "dropped", "withdrawn"):
            self.tell(report("reviewed", how=how))
        self.assertEqual(self.items(), ["Buy milk", "* REVIEW #1: Other", "REVIEW #123: Other", "ANSWER #12 Q1: Which colour?",
                                        "REVIEW claude-work #12: Theirs", "REVIEW #12 and more", "Do the REVIEW #12: no"])
        self.assertEqual([call[5:] for call in self.calls() if call[5] != "list"], [["remove", "REVIEW #12: Paint the bar"]])
        self.tell(report("reviewed", how="accepted", profile="claude-work", profiles=2))
        self.assertNotIn("REVIEW claude-work #12: Theirs", self.items())

    def test_a_question_and_a_report_of_one_item_are_two_items(self):
        self.tell(event(), report(), event("settled", how="answered"))
        self.assertEqual(self.items(), ["REVIEW #12: Paint the bar"])
        self.tell(event(question=2), report("reviewed", how="accepted"))
        self.assertEqual(self.items(), ["ANSWER #12 Q2: Which colour?"])

    def test_an_event_whose_label_is_not_of_its_kind_changes_nothing(self):
        self.keep("Buy milk", "REVIEW #12: Paint the bar", "ANSWER #12 Q1: Which colour?")
        for odd in (report(label="#12 Q1"), report("reviewed", label="#12 Q1"), event(label="#12"), event("settled", label="#12"),
                    report(label="12"), report(label="#١"), report(label="#1234567890"), report(label=None), report("reviewed", label=[]),
                    report("judged"), report(["review"]), report({"review": 1}), report(None)):
            self.tell(odd)
        self.assertEqual(self.items(), ["Buy milk", "REVIEW #12: Paint the bar", "ANSWER #12 Q1: Which colour?"])
        # An event of no kind at all does not keep the next one of its run from being told.
        self.tell(report(["review"]), report({"review": 1}), report(item=13))
        self.assertEqual(self.items()[3:], ["REVIEW #13: Paint the bar"])

    def test_it_runs_with_the_systems_python_and_takes_nothing_from_where_it_is_run(self):
        self.assertEqual(SCRIPT.read_text().splitlines()[0], "#!/usr/bin/python3 -I")
        self.assertTrue(os.access(SCRIPT, os.X_OK))


if __name__ == "__main__":
    unittest.main()
