"""Pipelines block tests: lcars/bin/lcars-pipelines against a stand-in for glab, and the block's rules
(lcars/quickshell/lcars/Modules/Pipelines.js) with node, its notification with stand-ins for
notify-send and xdg-open.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No GitLab is asked, and nothing is shown.
"""

import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
import unittest.mock
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-pipelines"
RULES = ROOT / "lcars" / "quickshell" / "lcars" / "Modules" / "Pipelines.js"
NODE = shutil.which("node")
SH = shutil.which("sh")

# A stand-in for glab. Each call is appended to $FAKE/calls as a JSON line: its arguments, its
# working directory, what its input is ("null" for /dev/null, "closed", or "other") and whether
# it is a terminal, whether it leads a session of its own, and the variables it was given that
# glab reads.
# A query that names currentUser is answered from $FAKE/mine, one that asks for stages or for who
# started a pipeline from $FAKE/details, any other from $FAKE/projects:
# <name>.fail makes it fail with that file on stderr, <name>.sleep makes it wait that many seconds,
# else it prints <name>.json.
STAND_IN = r"""#!%s -I
import json, os, stat, sys, time
fake = os.environ["FAKE"]
query = next((a[6:] for a in sys.argv if a.startswith("query=")), "")
try:
    found = os.fstat(0)
    null = os.stat("/dev/null")
    stdin = "null" if stat.S_ISCHR(found.st_mode) and found.st_rdev == null.st_rdev else "other"
except OSError:
    stdin = "closed"
keep = ("GLAB_NO_PROMPT", "NO_PROMPT", "GLAB_CHECK_UPDATE", "GLAB_SEND_TELEMETRY", "NO_COLOR", "GLAB_DEBUG_HTTP", "DEBUG")
with open(os.path.join(fake, "calls"), "a") as calls:
    calls.write(json.dumps({"args": sys.argv[1:], "cwd": os.getcwd(), "stdin": stdin, "tty": os.isatty(0),
                            "own_session": os.getsid(0) == os.getpid(),
                            "env": {k: os.environ[k] for k in keep if k in os.environ}}) + "\n")
name = "mine" if "currentUser" in query else "details" if "stages(" in query or "user { username }" in query else "projects"
base = os.path.join(fake, name)
if os.path.exists(base + ".sleep"):
    time.sleep(float(open(base + ".sleep").read()))
if os.path.exists(base + ".fail"):
    sys.stderr.write(open(base + ".fail").read())
    sys.exit(1)
if os.path.exists(base + ".json"):
    sys.stdout.write(open(base + ".json").read())
"""


def pipeline(number, status, started="2026-12-11T10:00:00Z", finished=None, duration=None, ref="main",
             project="acme/panel"):
    return {"id": "gid://gitlab/Ci::Pipeline/%d" % number, "status": status, "createdAt": "2026-12-11T09:59:00Z",
            "startedAt": started, "finishedAt": finished, "duration": duration,
            "path": "/%s/-/pipelines/%d" % (project, number), "ref": ref}


NO_DETAIL = {"stage": "", "stage_at": None, "stages": None, "job": "", "others": None}


def stage(name, status, *jobs, more=False):
    """A stage with its jobs, each (name, status) or (name, status, allowed to fail); `more` when
    GitLab holds more jobs than these."""
    return {"name": name, "status": status, "jobs": {"pageInfo": {"hasNextPage": more}, "nodes": [
        {"name": j[0], "status": j[1], "allowFailure": len(j) > 2 and j[2]} for j in jobs]}}


def staged(*stages, more=False):
    """A pipeline's stages as GitLab gives them; `more` when it holds more than these."""
    return {"pageInfo": {"hasNextPage": more}, "nodes": list(stages)}


def details(pipelines=(), others=()):
    """The answer to the query for stages and jobs: `pipelines` are lists of stages (None for a
    pipeline GitLab does not find), `others` lists of (status, username) for a project's pipelines."""
    data = {}
    for i, stages in enumerate(pipelines):
        data["d%d" % i] = {"pipeline": None if stages is None else {"stages": staged(*stages)}}
    for i, runs in enumerate(others):
        data["o%d" % i] = None if runs is None else {"pipelines": {"nodes": [
            {"status": status, "user": None if who is None else {"username": who}} for status, who in runs]}}
    return {"data": data}


def request(title, branch, head, project="acme/panel"):
    return {"title": title, "sourceBranch": branch, "webUrl": "https://gitlab.example/%s/-/merge_requests/7" % project,
            "project": {"fullPath": project, "webUrl": "https://gitlab.example/" + project}, "headPipeline": head}


def mine(*requests, username="pat"):
    return {"data": {"currentUser": {"username": username, "authoredMergeRequests": {"nodes": list(requests)}}}}


def projects(*lists):
    data = {}
    for i, (path, pipelines) in enumerate(lists):
        data["p%d" % i] = None if pipelines is None else {
            "fullPath": path, "webUrl": "https://gitlab.example/" + path, "pipelines": {"nodes": pipelines}}
    return {"data": data}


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


class LcarsPipelines(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-pipelines-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.fake = self.tmp / "fake"
        self.fake.mkdir()
        self.home = self.tmp / "home"
        self.home.mkdir()
        stand_in = self.bin / "glab"
        stand_in.write_text(STAND_IN % sys.executable)
        stand_in.chmod(0o755)

    def say(self, name, answer):
        (self.fake / name).write_text(answer if isinstance(answer, str) else json.dumps(answer))

    def calls(self):
        path = self.fake / "calls"
        return [json.loads(line) for line in path.read_text().splitlines()] if path.exists() else []

    def run_script(self, *args, path=None, cwd=None):
        """Runs the helper with its input on a pipe that stays open, as a program that waits would see it."""
        env = {"PATH": str(self.bin) if path is None else path, "FAKE": str(self.fake), "HOME": str(self.home),
               "GLAB_DEBUG_HTTP": "1", "DEBUG": "1"}
        reader, writer = os.pipe()
        try:
            run = subprocess.run([sys.executable, "-I", str(SCRIPT), *args], stdin=reader, capture_output=True,
                                 text=True, env=env, timeout=120, cwd=cwd)
        finally:
            os.close(reader)
            os.close(writer)
        return run.returncode, (json.loads(run.stdout) if run.stdout.strip() else None)

    def notes(self):
        return self.home / ".local" / "state" / "lcars" / "pipelines.json"

    def test_without_the_program_nothing_is_asked(self):
        empty = self.tmp / "empty"
        empty.mkdir()
        status, told = self.run_script(path=str(empty))
        self.assertEqual(status, 0)
        self.assertEqual(told["state"], "no_program")
        self.assertEqual(told["rows"], [])
        self.assertEqual(self.calls(), [])

    def test_the_program_token_names_another_program(self):
        other = self.bin / "gitlab-client"
        shutil.copy(self.bin / "glab", other)
        (self.bin / "glab").unlink()
        self.say("mine.json", mine())
        self.assertEqual(self.run_script()[1]["state"], "no_program")
        self.assertEqual(self.run_script("--program", str(other))[1]["state"], "ok")
        self.assertEqual(self.run_script("--program", "gitlab-client")[1]["state"], "ok")
        self.assertEqual(self.run_script("--program", "bin/gitlab-client", path="", cwd=str(self.tmp))[1]["state"], "ok")

    def test_open_merge_requests_and_their_head_pipelines(self):
        self.say("mine.json", mine(
            request("Fix the login timeout", "fix-login", pipeline(41, "RUNNING")),
            request("Bump the toolchain", "toolchain", pipeline(40, "FAILED", finished="2026-12-11T10:03:00Z",
                                                                  duration=170, project="acme/tools"),
                    project="acme/tools"),
            request("Draft: notes", "notes", None)))
        status, told = self.run_script()
        self.assertEqual(status, 0)
        self.assertEqual(told["state"], "ok")
        self.assertEqual(told["error"], "")
        start = 1796983200        # 2026-12-11T10:00:00Z
        self.assertEqual(told["rows"], [
            {"id": "gid://gitlab/Ci::Pipeline/41", "status": "running", "project": "acme/panel", "ref": "fix-login",
             "title": "Fix the login timeout", "url": "https://gitlab.example/acme/panel/-/pipelines/41",
             "started": start, "finished": None, "duration": None, "newest": True, **NO_DETAIL},
            {"id": "gid://gitlab/Ci::Pipeline/40", "status": "failed", "project": "acme/tools", "ref": "toolchain",
             "title": "Bump the toolchain", "url": "https://gitlab.example/acme/tools/-/pipelines/40",
             "started": start, "finished": start + 180, "duration": 170, "newest": True, **NO_DETAIL}])
        self.assertEqual(told["details"], "the answer is not JSON")      # the stand-in has no stages to tell: the rows stand
        first = next(a[6:] for a in self.calls()[0]["args"] if a.startswith("query="))
        self.assertIn("headPipeline { id status createdAt startedAt finishedAt duration path ref }", first)   # as before the stages
        self.assertEqual(told["counts"], {"running": 1, "failed": 1})
        self.assertEqual((told["running"], told["failed"]), (1, 1))
        self.assertEqual(told["ended"], [])

    def load(self):
        loader = importlib.machinery.SourceFileLoader("lcars_pipelines", str(SCRIPT))
        module = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_pipelines", loader))
        loader.exec_module(module)
        return module

    def two(self):
        """One merge request whose pipeline runs and one whose pipeline failed, each with its number."""
        self.say("mine.json", mine(
            request("Fix the bar's left elbow", "elbow", pipeline(41, "RUNNING")),
            request("Meters: a card for the GPU", "gpu", pipeline(40, "FAILED", finished="2026-12-11T10:04:00Z", duration=240,
                                                                  project="acme/tools"), project="acme/tools")))

    def test_the_stage_and_job_of_a_pipeline_under_way_and_of_one_that_failed(self):
        self.two()
        self.say("details.json", details(
            pipelines=[[stage("prepare", "success", ("fetch", "SUCCESS")), stage("build", "success", ("compile", "SUCCESS")),
                        stage("test", "running", ("lint", "SUCCESS"), ("unit-tests", "RUNNING"), ("docs", "PENDING")),
                        stage("package", "created"), stage("deploy", "created")],
                       [stage("prepare", "success"), stage("build", "failed", ("style", "FAILED", True),
                                                           ("compile-arm", "FAILED"), ("compile-x86", "SUCCESS")),
                        stage("test", "skipped"), stage("deploy", "skipped")]],
            others=[[("FAILED", "pat"), ("FAILED", "kim"), ("SUCCESS", "lee"), ("FAILED", "kim"), ("SUCCESS", None),
                     ("RUNNING", "lee")]]))
        status, told = self.run_script()
        self.assertEqual((status, told["state"], told["details"]), (0, "ok", ""))
        running, failed = told["rows"]
        self.assertEqual({k: running[k] for k in NO_DETAIL},
                         {"stage": "test", "stage_at": 3, "stages": 5, "job": "unit-tests", "others": None})
        self.assertEqual({k: failed[k] for k in NO_DETAIL},
                         {"stage": "build", "stage_at": 2, "stages": 4, "job": "compile-arm", "others": {"failed": 2, "of": 4}})
        self.assertEqual(sorted(running), sorted(["id", "status", "project", "ref", "title", "url", "started", "finished",
                                                  "duration", "newest"] + list(NO_DETAIL)))
        mine_call, asked = self.calls()
        query = next(a[6:] for a in asked["args"] if a.startswith("query="))
        for part in ("$q0: ID!, $g0: CiPipelineID!", "d0: project(fullPath: $q0) { pipeline(id: $g0) { stages(first: 15) { pageInfo",
                     "d1: project(fullPath: $q1)", "jobs(first: 40) { pageInfo { hasNextPage } nodes { name status allowFailure } }",
                     "o0: project(fullPath: $o0) { pipelines(first: 30) { nodes { status user { username } } } }"):
            self.assertIn(part, query)
        self.assertNotIn("d2:", query)
        self.assertNotIn("o1:", query)
        args = asked["args"]
        fields = [(args[i - 1], a) for i, a in enumerate(args) if "=" in a and not a.startswith("query=")]
        self.assertEqual(fields, [("-f", "q0=acme/panel"), ("-f", "q1=acme/tools"), ("-f", "g0=gid://gitlab/Ci::Pipeline/41"),
                                  ("-f", "g1=gid://gitlab/Ci::Pipeline/40"), ("-f", "o0=acme/tools")])       # none read as a file
        self.assertEqual(asked["args"][:2], ["api", "graphql"])
        self.assertEqual(asked["stdin"], "null")

    def test_a_gitlab_that_refuses_the_stages_leaves_the_rows_as_they_were(self):
        self.two()
        for name, answer, why in (("details.fail", "error: field 'stages' does not exist\n", "error: field 'stages' does not exist"),
                                  ("details.fail", "HTTP 401 Unauthorized\n", "HTTP 401 Unauthorized"),
                                  ("details.json", "<html>", "the answer is not JSON"),
                                  ("details.json", {"errors": [{"message": "Query has complexity of 300"}]},
                                   "Query has complexity of 300")):
            with self.subTest(why):
                for old in self.fake.glob("details.*"):
                    old.unlink()
                self.say(name, answer)
                status, told = self.run_script()
                self.assertEqual((status, told["state"], told["error"], told["details"]), (0, "ok", "", why))
                self.assertEqual([{k: r[k] for k in NO_DETAIL} for r in told["rows"]], [NO_DETAIL, NO_DETAIL])
                self.assertEqual((told["running"], told["failed"]), (1, 1))

    def test_the_others_are_told_under_the_failed_pipeline_only(self):
        self.say("mine.json", mine(
            request("Runs", "runs", pipeline(41, "RUNNING", project="acme/tools"), project="acme/tools"),
            request("Failed", "failed", pipeline(40, "FAILED", project="acme/tools"), project="acme/tools")))
        self.say("details.json", details(pipelines=[[stage("test", "running")], [stage("test", "failed")]],
                                         others=[[("FAILED", "kim"), ("SUCCESS", "lee")]]))
        status, told = self.run_script()
        self.assertEqual([r["others"] for r in told["rows"]], [None, {"failed": 1, "of": 2}])

    def test_stages_are_asked_only_of_what_is_under_way_or_failed_newest(self):
        self.say("mine.json", mine(request("Done", "done", pipeline(1, "SUCCESS", finished="2026-12-11T10:04:00Z")),
                                   request("Waits", "waits", pipeline(2, "MANUAL"))))
        self.say("projects.json", projects(("acme/panel", [pipeline(5, "SUCCESS"), pipeline(4, "FAILED")])))
        status, told = self.run_script("--project", "acme/panel")
        self.assertEqual((told["state"], told["details"]), ("ok", ""))
        self.assertEqual(len(self.calls()), 2)              # the merge requests and the project: an old failure is not asked about

    def test_at_most_six_pipelines_and_three_projects_are_asked_about(self):
        self.say("mine.json", mine(*[
            request("Run %d" % n, "run-%d" % n, pipeline(n, "FAILED", project="acme/p%d" % n), project="acme/p%d" % n)
            for n in range(1, 9)]))
        self.say("details.json", details())
        status, told = self.run_script()
        query = next(a[6:] for a in self.calls()[1]["args"] if a.startswith("query="))
        self.assertIn("d5:", query)
        self.assertNotIn("d6:", query)
        self.assertIn("o2:", query)
        self.assertNotIn("o3:", query)

    def test_where_a_pipeline_stands_among_its_stages(self):
        where = self.load().where
        plain = {"nodes": [{"name": "build", "status": "success"}, {"name": "test", "status": "PENDING"},
                           {"name": "deploy", "status": "created"}]}
        self.assertEqual(where(plain, False), {"stage": "test", "stage_at": 2, "stages": 3, "job": ""})
        self.assertEqual(where(plain, True), {})                # nothing failed
        for nothing in ({"nodes": []}, None, [], "x"):
            self.assertEqual(where(nothing, False), {})
        waits = staged(stage("build", "success"), stage("deploy", "manual", ("to-prod", "MANUAL")))
        self.assertEqual(where(waits, False), {"stage": "deploy", "stage_at": 2, "stages": 2, "job": "to-prod"})
        later = staged(stage("build", "success"), stage("release", "scheduled", ("at-night", "SCHEDULED")))
        self.assertEqual(where(later, False), {"stage": "release", "stage_at": 2, "stages": 2, "job": "at-night"})
        soft = staged(stage("lint", "failed", ("style", "FAILED", True)))
        self.assertEqual(where(soft, True)["job"], "style")     # the only failure, though it was allowed
        queued = staged(stage("test", "running", ("a", "PENDING"), ("b", "CREATED")))
        self.assertEqual(where(queued, False)["job"], "a")
        mixed = staged(stage("test", "running", ("lint", "PENDING"), ("unit-tests", "RUNNING")))
        self.assertEqual(where(mixed, False)["job"], "unit-tests")    # the one that runs, before one that waits
        self.assertEqual(where({"nodes": [{"name": None, "status": None, "jobs": None}, stage("x", "failed", ("j", "FAILED"))]}, True),
                         {"stage": "x", "stage_at": 2, "stages": 2, "job": "j"})

    def test_the_stage_that_runs_comes_before_one_that_only_waits(self):
        where = self.load().where
        for first, status in (("approve", "manual"), ("queue", "pending"), ("later", "scheduled")):
            stages = staged(stage(first, status, ("early", status.upper())), stage("test", "running", ("unit", "RUNNING")))
            self.assertEqual(where(stages, False), {"stage": "test", "stage_at": 2, "stages": 2, "job": "unit"}, first)
        waiting = staged(stage("approve", "manual", ("ok", "MANUAL")), stage("queue", "pending", ("q", "PENDING")))
        self.assertEqual(where(waiting, False)["stage"], "queue")            # one that waits to run, before one that waits for a person

    def test_a_count_cut_short_is_not_shown_as_the_whole(self):
        where = self.load().where
        many = staged(stage("a", "success"), stage("b", "running", ("j", "RUNNING")), more=True)
        self.assertEqual(where(many, False), {"stage": "b", "stage_at": 2, "stages": None, "job": "j"})
        crowd = staged(stage("build", "failed", ("style", "FAILED", True), ("ok", "SUCCESS"), more=True))
        self.assertEqual(where(crowd, True)["job"], "")         # the failure that counts may be among the jobs not given
        sure = staged(stage("build", "failed", ("style", "FAILED", True), ("compile", "FAILED"), more=True))
        self.assertEqual(where(sure, True)["job"], "compile")

    def test_only_other_peoples_newest_ten_count(self):
        module = self.load()
        runs = [{"status": "FAILED", "user": {"username": "pat"}}] * 5 + [{"status": "FAILED", "user": {"username": "kim"}}] * 3
        runs += [{"status": "SUCCESS", "user": {"username": "lee"}}] * 9 + [{"status": "FAILED", "user": {"username": "kim"}}] * 4
        self.assertEqual(module.by_others(runs, "pat"), {"failed": 3, "of": 10})
        self.assertIsNone(module.by_others(runs[:5], "pat"))
        self.assertIsNone(module.by_others([{"status": "FAILED", "user": None}, {"status": "FAILED"}], "pat"))

    def test_one_query_asked_without_a_way_to_prompt(self):
        self.say("mine.json", mine())
        self.run_script()
        calls = self.calls()
        self.assertEqual(len(calls), 1)
        call = calls[0]
        self.assertEqual(call["args"][:4], ["api", "graphql", "-f", call["args"][3]])
        query = call["args"][3]
        for field in ("currentUser", "authoredMergeRequests(state: opened, sort: UPDATED_DESC", "sourceBranch",
                      "headPipeline", "fullPath", "startedAt", "finishedAt", "duration", "path"):
            self.assertIn(field, query)
        self.assertNotIn("--hostname", call["args"])
        self.assertEqual(call["cwd"], "/")
        self.assertEqual(call["env"], {"GLAB_NO_PROMPT": "true", "NO_PROMPT": "true", "GLAB_CHECK_UPDATE": "false",
                                       "GLAB_SEND_TELEMETRY": "false", "NO_COLOR": "1"})

    def test_the_program_has_no_input_and_no_terminal(self):
        self.say("mine.json", mine())
        self.run_script()
        call = self.calls()[0]
        self.assertEqual(call["stdin"], "null")
        self.assertFalse(call["tty"])
        self.assertTrue(call["own_session"])

    def test_the_host_is_passed_on(self):
        self.say("mine.json", mine())
        self.run_script("--host", "gitlab.example")
        self.assertEqual(self.calls()[0]["args"][2:4], ["--hostname", "gitlab.example"])

    def test_signed_out(self):
        self.say("mine.json", {"data": {"currentUser": None}})
        told = self.run_script()[1]
        self.assertEqual(told["state"], "signed_out")
        (self.fake / "mine.json").unlink()
        self.say("mine.fail", "glab: 401 Unauthorized (HTTP 401)\n")
        self.assertEqual(self.run_script()[1]["state"], "signed_out")

    def test_401_counts_only_as_a_word_after_http(self):
        for said, state in (("dial tcp [2606:4700:90:0:f22e:fbec:5bed:a401]:443: i/o timeout\n", "no_answer"),
                            ("glab: 502 Bad Gateway <html>Ray ID: 8a1401b2</html>\n", "no_answer"),
                            ("dial tcp 192.0.2.7:401: connect: connection refused\n", "no_answer"),
                            ("glab: HTTP 401: invalid credentials\n", "signed_out"),
                            ("POST https://gitlab.example/api/graphql: HTTP/1.1 401\n", "signed_out")):
            with self.subTest(said=said):
                self.say("mine.fail", said)
                told = self.run_script()[1]
                self.assertEqual(told["state"], state)
                self.assertEqual(told["error"], said.strip())

    def test_no_answer(self):
        self.say("mine.fail", "\nerror connecting to gitlab.com: dial tcp: lookup gitlab.com: no such host\n")
        told = self.run_script()[1]
        self.assertEqual(told["state"], "no_answer")
        self.assertEqual(told["error"], "error connecting to gitlab.com: dial tcp: lookup gitlab.com: no such host")
        (self.fake / "mine.fail").unlink()
        for said in ("<html>maintenance</html>", json.dumps({"errors": [{"message": "Field 'x' doesn't exist"}]})):
            with self.subTest(said=said):
                self.say("mine.json", said)
                told = self.run_script()[1]
                self.assertEqual(told["state"], "no_answer")
                self.assertNotEqual(told["error"], "")

    def test_a_program_that_does_not_answer_in_time_is_stopped(self):
        loader = importlib.machinery.SourceFileLoader("lcars_pipelines", str(SCRIPT))
        module = importlib.util.module_from_spec(importlib.util.spec_from_loader("lcars_pipelines", loader))
        loader.exec_module(module)
        module.TIMEOUT = 1
        self.say("mine.sleep", "30")
        began = time.monotonic()
        with unittest.mock.patch.dict("os.environ", {"FAKE": str(self.fake)}):
            with self.assertRaises(module.Refused) as caught:
                module.ask(str(self.bin / "glab"), "", module.MINE, [])
        self.assertLess(time.monotonic() - began, 20)
        self.assertEqual((caught.exception.state, caught.exception.error), ("no_answer", "no answer within 1 s"))

    def test_projects_are_asked_with_their_newest_pipelines(self):
        self.say("mine.json", mine(request("Fix the login timeout", "fix-login", pipeline(41, "RUNNING")), username="pat"))
        self.say("projects.json", projects(
            ("acme/panel", [pipeline(41, "RUNNING", ref="refs/merge-requests/7/head"),
                            pipeline(39, "SUCCESS", finished="2026-12-11T10:07:00Z", duration=420)]),
            ("acme/tools", [pipeline(38, "FAILED", ref="main", project="acme/tools"),
                            pipeline(37, "FAILED", ref="main", project="acme/tools")]),
            ("acme/gone", None)))
        told = self.run_script("--project", "acme/panel", "--project", "acme/tools", "--project", "acme/gone",
                               "--rows", "2")[1]
        self.assertEqual([(r["id"][-2:], r["project"], r["ref"], r["newest"]) for r in told["rows"]], [
            ("41", "acme/panel", "fix-login", True), ("39", "acme/panel", "main", False),
            ("38", "acme/tools", "main", True), ("37", "acme/tools", "main", False)])
        self.assertEqual(told["failed"], 1)
        self.assertEqual(told["counts"], {"running": 1, "success": 1, "failed": 2})
        second = self.calls()[1]["args"]
        query = second[second.index("-f") + 1]
        self.assertIn("p2: project(fullPath: $p2)", query)
        self.assertIn("pipelines(first: $rows, username: $user)", query)
        fields = second[second.index("-f") + 2:]
        self.assertEqual(fields, ["-f", "p0=acme/panel", "-f", "p1=acme/tools", "-f", "p2=acme/gone", "-F", "rows=2",
                                  "-f", "user=pat"])

    def test_no_more_than_rows_pipelines_of_a_project(self):
        self.say("mine.json", mine())
        self.say("projects.json", projects(("acme/panel", [pipeline(n, "SUCCESS", finished="2026-12-11T10:07:00Z")
                                                           for n in (44, 43, 42, 41)])))
        told = self.run_script("--project", "acme/panel", "--rows", "2")[1]
        self.assertEqual([(r["id"][-2:], r["newest"]) for r in told["rows"]], [("44", True), ("43", False)])

    def test_scope_all_names_no_user(self):
        self.say("mine.json", mine())
        self.say("projects.json", projects(("acme/panel", [])))
        self.run_script("--project", "acme/panel", "--scope", "all")
        second = self.calls()[1]["args"]
        self.assertNotIn("username", second[second.index("-f") + 1])
        self.assertFalse(any(arg.startswith("user=") for arg in second))

    def test_a_pipeline_seen_under_way_is_told_once_when_it_ends(self):
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "RUNNING")),
                                   request("Old", "old", pipeline(30, "FAILED", finished="2026-12-11T10:01:00Z"))))
        first = self.run_script("--track")[1]
        self.assertEqual(first["ended"], [])
        self.assertEqual(list(json.loads(self.notes().read_text())["under_way"]), ["gid://gitlab/Ci::Pipeline/41"])
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "SUCCESS", finished="2026-12-11T10:07:00Z",
                                                                         duration=420)),
                                   request("Old", "old", pipeline(30, "FAILED", finished="2026-12-11T10:01:00Z"))))
        second = self.run_script("--track")[1]
        self.assertEqual([(r["id"][-2:], r["status"], r["duration"]) for r in second["ended"]], [("41", "success", 420)])
        self.assertEqual(self.run_script("--track")[1]["ended"], [])

    def test_a_pipeline_that_waits_for_a_person_is_still_followed(self):
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "PENDING"))))
        self.run_script("--track")
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "MANUAL"))))
        self.assertEqual(self.run_script("--track")[1]["ended"], [])
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "CANCELED", finished="2026-12-11T10:02:00Z"))))
        self.assertEqual([r["status"] for r in self.run_script("--track")[1]["ended"]], ["canceled"])

    def test_a_failed_ask_leaves_the_notes_alone(self):
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "RUNNING"))))
        self.run_script("--track")
        before = self.notes().read_text()
        (self.fake / "mine.json").unlink()
        self.say("mine.fail", "network is unreachable\n")
        self.assertEqual(self.run_script("--track")[1]["state"], "no_answer")
        self.assertEqual(self.notes().read_text(), before)

    def test_a_pipeline_noted_three_days_ago_is_forgotten(self):
        now = int(time.time())
        self.notes().parent.mkdir(parents=True)
        self.notes().write_text(json.dumps({"under_way": {"gid://gitlab/Ci::Pipeline/9": now - 3 * 86400 - 60,
                                                          "gid://gitlab/Ci::Pipeline/8": now - 2 * 86400}}))
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "RUNNING"))))
        self.run_script("--track")
        self.assertEqual(sorted(json.loads(self.notes().read_text())["under_way"]),
                         ["gid://gitlab/Ci::Pipeline/41", "gid://gitlab/Ci::Pipeline/8"])

    def test_without_track_nothing_is_written(self):
        self.say("mine.json", mine(request("Fix", "fix-login", pipeline(41, "RUNNING"))))
        self.run_script()
        self.assertEqual(list(self.home.iterdir()), [])

    def test_a_wrong_argument_is_refused(self):
        for args in (["--rows", "0"], ["--rows", "x"], ["--scope", "some"], ["--project", " "], ["--program", ""],
                     ["name"], ["--track", "now"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args), (2, None))
        self.assertEqual(self.calls(), [])


@unittest.skipUnless(NODE, "node is not installed")
class PipelineRules(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(RULES)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    @staticmethod
    def row(status, project="acme/panel", ref="main", started=1000, finished=None, duration=None, newest=True,
            url="https://gitlab.example/acme/panel/-/pipelines/1", number=1):
        return {"id": "gid://gitlab/Ci::Pipeline/%d" % number, "status": status, "project": project, "ref": ref,
                "title": "", "url": url, "started": started, "finished": finished, "duration": duration,
                "newest": newest}

    def test_the_line_under_a_pipeline_says_where_it_stands(self):
        run = dict(self.row("running"), stage="test", stage_at=3, stages=5, job="unit-tests")
        fail = dict(self.row("failed"), stage="build", stage_at=2, stages=4, job="compile-arm")
        self.assertEqual(self.calls(["stageLine", run], ["stageLine", fail], ["stageLine", dict(run, job="")],
                                    ["stageLine", dict(run, stage_at=None)], ["stageLine", dict(run, stage_at=6)],
                                    ["stageLine", dict(run, stage="")], ["stageLine", self.row("running")],
                                    ["stageLine", None]), [
            "stage 3 of 5: test, job unit-tests", "failed in stage 2 of 4: build, job compile-arm", "stage 3 of 5: test",
            "stage: test, job unit-tests", "stage 6: test, job unit-tests", "", "", ""])
        self.assertEqual(self.calls(["stageLine", dict(run, stages=None)], ["stageLine", dict(fail, stages=None, job="")]),
                         ["stage 3: test, job unit-tests", "failed in stage 2: build"])     # more stages than were asked for

    def test_the_line_under_a_failed_pipeline_says_how_the_others_fared(self):
        fail = self.row("failed")
        self.assertEqual(self.calls(["othersLine", dict(fail, others={"failed": 4, "of": 10})],
                                    ["othersLine", dict(fail, others={"failed": 0, "of": 3})],
                                    ["othersLine", dict(fail, others=None)], ["othersLine", fail],
                                    ["othersLine", dict(fail, others={"failed": 5, "of": 3})],
                                    ["othersLine", dict(fail, others={"failed": 1, "of": 0})],
                                    ["othersLine", dict(fail, others="4 of 10")], ["othersLine", None]), [
            "others: 4 of their last 10 here failed", "others: 0 of their last 3 here failed", "", "", "", "", "", ""])

    def test_the_block_is_quiet_while_nothing_runs_and_nothing_failed(self):
        ok = {"state": "ok", "rows": [], "running": 0, "failed": 0}
        self.assertEqual(self.calls(["summary", ok], ["summary", dict(ok, running=2)], ["summary", dict(ok, failed=1)],
                                    ["summary", {"state": "signed_out"}], ["summary", {"state": "no_answer"}],
                                    ["summary", None]), [
            {"state": "ok", "running": 0, "failed": 0, "alert": False, "quiet": True},
            {"state": "ok", "running": 2, "failed": 0, "alert": False, "quiet": False},
            {"state": "ok", "running": 0, "failed": 1, "alert": True, "quiet": False},
            {"state": "signed_out", "running": 0, "failed": 0, "alert": False, "quiet": False},
            {"state": "no_answer", "running": 0, "failed": 0, "alert": False, "quiet": True},
            {"state": "", "running": 0, "failed": 0, "alert": False, "quiet": True}])

    def test_with_no_answer_old_rows_are_kept_and_marked(self):
        kept = {"state": "ok", "error": "", "rows": [self.row("failed", project="acme/tools", ref="toolchain"),
                                                     self.row("running", ref="fix-login", number=2)],
                "running": 1, "failed": 1, "ended": [self.row("success", number=3)]}
        told = {"state": "no_answer", "error": "dial tcp: lookup gitlab.example: no such host", "rows": []}
        stale, fresh, none = self.calls(["shown", told, kept, 1796983200], ["shown", kept, kept, 1796983200],
                                        ["shown", told, None, 0])
        self.assertEqual(stale, dict(kept, state="no_answer", error=told["error"], ended=[], kept_at=1796983200))
        self.assertEqual((fresh, none), (kept, told))
        summary, lines, signed_out = self.calls(["summary", stale], ["lines", stale, 3],
                                                ["lines", dict(kept, state="signed_out"), 3])
        self.assertEqual(summary["state"], "no_answer")
        self.assertFalse(summary["alert"])
        self.assertEqual((lines, signed_out), ([], []))

    def test_the_time_of_the_kept_rows(self):
        noon = int(time.mktime((2026, 12, 11, 12, 5, 0, 0, 0, -1)))
        earlier = noon - 2 * 86400
        self.assertEqual(self.calls(["clock", noon, noon + 3600], ["clock", earlier, noon], ["clock", None, noon],
                                    ["clock", 0, noon]),
                         [time.strftime("%H:%M", time.localtime(noon)),
                          time.strftime("%Y-%m-%d %H:%M", time.localtime(earlier)), "", ""])

    def test_the_block_names_failures_first_then_those_under_way(self):
        told = {"state": "ok", "rows": [
            self.row("running", ref="fix-login", number=1), self.row("success", number=2),
            self.row("failed", project="acme/tools", ref="toolchain", number=3),
            self.row("failed", project="acme/tools", ref="old", newest=False, number=4),
            self.row("pending", ref="docs", number=5), self.row("running", ref="ci", number=6)]}
        fits, over = self.calls(["lines", told, 4], ["lines", told, 3])
        self.assertEqual(fits, ["tools toolchain", "panel fix-login", "panel docs", "panel ci"])
        self.assertEqual(over, ["tools toolchain", "panel fix-login", "+2"])

    def test_lengths_of_time(self):
        self.assertEqual(self.calls(["lasted", 45], ["lasted", 420], ["lasted", 3900], ["lasted", 2 * 86400 + 3 * 3600],
                                    ["lasted", None], ["spoken", 45], ["spoken", 420], ["spoken", 3900], ["spoken", 3600]),
                         ["45S", "7M", "1H 05M", "2D 03H", "", "45 s", "7 min", "1 h 5 min", "1 h"])

    def test_how_long_a_pipeline_ran(self):
        self.assertEqual(self.calls(["took", self.row("running", started=1000), 1300],
                                    ["took", self.row("success", started=1000, finished=1500, duration=420), 9999],
                                    ["took", self.row("failed", started=1000, finished=1180), 9999],
                                    ["took", self.row("pending", started=None), 9999],
                                    ["took", self.row("manual", started=1000), 99999],
                                    ["took", self.row("manual", started=1000, duration=120), 99999],
                                    ["took", self.row("skipped", started=1000), 99999]),
                         [300, 420, 180, None, None, 120, None])

    def test_the_notification_of_an_end(self):
        passed, failed, canceled = self.calls(
            ["notice", self.row("success", ref="fix-login", started=1000, finished=1420, duration=420)],
            ["notice", self.row("failed", project="acme/tools", started=1000, finished=1180)],
            ["notice", self.row("canceled", started=1000, finished=1120)])
        self.assertEqual(passed, {"summary": "acme/panel · fix-login", "body": "passed after 7 min", "critical": False})
        self.assertEqual(failed, {"summary": "acme/tools · main", "body": "failed after 3 min", "critical": True})
        self.assertEqual(canceled["body"], "canceled after 2 min")

    def test_the_interval(self):
        self.assertEqual(self.calls(["interval", None, 0], ["interval", None, 2], ["interval", 10, 0], ["interval", 90, 3],
                                    ["interval", "junk", 1]), [300, 60, 30, 90, 60])

    def test_the_pause_between_asks_that_the_pointer_brings(self):
        self.assertEqual(self.calls(*(["hover", token] for token in (None, 15, 40.9, 1, 5, 0, -3, "20", " ", "junk", True, [], {},
                                                                      False, "1e999", 86400, 86401, 1e12, "-5", 0.5))),
                         [15, 15, 40, 5, 5, 0, 0, 20, 15, 15, 15, 15, 15, 0, 15, 86400, 86400, 86400, 0, 5])

    def test_the_helpers_arguments_from_the_token(self):
        self.assertEqual(self.calls(["args", None], ["args", {"program": "~/bin/glab", "host": "gitlab.example",
                                                              "projects": ["acme/panel", " ", "acme/tools"], "rows": 50,
                                                              "scope": "all"}]), [
            ["--program", "glab", "--rows", "3", "--scope", "mine"],
            ["--program", "~/bin/glab", "--host", "gitlab.example", "--project", "acme/panel", "--project", "acme/tools",
             "--rows", "20", "--scope", "all"]])

    def test_only_web_addresses_open(self):
        self.assertEqual(self.calls(["openable", "https://gitlab.example/x"], ["openable", "http://h/x"],
                                    ["openable", "file:///etc/passwd"], ["openable", ""], ["openable", "javascript:x"]),
                         [True, True, False, False, False])

    def test_marks_take_the_themes_roles(self):
        self.assertEqual(self.calls(*[["tone", s] for s in ("success", "failed", "running", "pending", "canceled", "manual")]),
                         ["ok", "urgent", "link", "warning", "inactive", "frame_tertiary"])

    @unittest.skipUnless(SH, "sh is not installed")
    def test_the_notification_is_sent_without_sound_and_its_action_opens_the_page(self):
        tmp = Path(tempfile.mkdtemp(prefix="lcars-pipelines-notice-"))
        self.addCleanup(shutil.rmtree, tmp, ignore_errors=True)
        for name, action in (("notify-send", 'printf "%s\\n" "$@" > "$FAKE/notify"; echo default'),
                             ("xdg-open", 'printf "%s\\n" "$@" > "$FAKE/opened"')):
            (tmp / name).write_text("#!%s\n%s\n" % (SH, action))
            (tmp / name).chmod(0o755)
        failed, passed = self.calls(
            ["noticeCommand", self.row("failed", started=1000, finished=1180), "PIPELINES"],
            ["noticeCommand", self.row("success", started=1000, finished=1060, url="file:///etc/passwd"), "PIPELINES"])
        for command, urgency, opened in ((failed, ["-u", "critical", "-t", "0"], True), (passed, ["-u", "normal"], False)):
            with self.subTest(urgency=urgency):
                for name in ("notify", "opened"):
                    (tmp / name).unlink(missing_ok=True)
                subprocess.run([SH] + command[1:], env={"PATH": str(tmp), "FAKE": str(tmp)}, timeout=30, check=True)
                sent = (tmp / "notify").read_text().splitlines()
                self.assertEqual(sent[:2], ["-a", "PIPELINES"])
                self.assertEqual(sent[2:2 + len(urgency)], urgency)
                self.assertIn("boolean:suppress-sound:true", sent)
                self.assertIn("default=Open", sent)
                self.assertEqual(sent[-2], "acme/panel · main")
                self.assertEqual((tmp / "opened").exists(), opened)
                if opened:
                    self.assertEqual((tmp / "opened").read_text(), "https://gitlab.example/acme/panel/-/pipelines/1\n")



class TheFrameAsksForThePointer(unittest.TestCase):
    """That the parts are joined; what only a running frame shows is tried in a hidden session."""

    FRAME = ("lcars", "quickshell", "lcars")

    @staticmethod
    def source(*parts):
        return ROOT.joinpath(*parts).read_text(encoding="utf-8")

    def test_the_state_takes_the_pause_from_the_rule(self):
        state = self.source(*self.FRAME, "PipelinesState.qml")
        self.assertIn("PipelinesLib.hover(config.hover)", state)
        self.assertIn("if (hoverSeconds > 0 && Date.now() - askedAt >= 1000 * hoverSeconds) {", state)

    def test_the_block_and_the_card_look_each_second_while_the_pointer_stays(self):
        for parts, over in ((("Modules", "Pipelines.qml"), "root.containsMouse"), (("Popups", "PipelinesPopup.qml"), "root.pointerOver")):
            source = self.source(*self.FRAME, *parts)
            self.assertRegex(source, r"interval: 1000\n\s+running: [^\n]*%s && PipelinesState\.hoverSeconds > 0\n\s+repeat: true\n"
                                     r"\s+triggeredOnStart: true\n\s+onTriggered: PipelinesState\.look\(\)" % over.replace(".", "\\."))

    def test_a_card_that_hides_forgets_the_pointer_and_one_that_opens_looks(self):
        popup = self.source(*self.FRAME, "Popups", "PipelinesPopup.qml")
        self.assertRegex(popup, r"PipelinesState\.look\(\);\n\s+\} else \{\n\s+pointerOver = false;")
        self.assertIn("running: root.visible && root.pointerOver", popup)

    def test_an_ask_of_any_kind_starts_the_regular_pace_anew(self):
        block = self.source(*self.FRAME, "Modules", "Pipelines.qml")
        self.assertRegex(block, r"function onAskedAtChanged\(\) \{\n\s+if \(pace\.running\) \{\n\s+pace\.restart\(\);")

    def test_the_token_has_its_default_and_the_docs_name_it(self):
        self.assertEqual(json.loads(self.source("lcars", "tokens.json"))["pipelines"]["hover"], 15)
        for doc in ("blocks.md", "make-it-yours.md"):
            self.assertIn("`hover`", self.source("docs", doc))

    def test_every_variants_pill_can_be_a_button_and_turn_its_glyph(self):
        pills = sorted(ROOT.glob("*/quickshell/lcars/Frame/Pill.qml"))
        self.assertGreaterEqual(len(pills), 2)
        for pill in pills:
            source = pill.read_text(encoding="utf-8")
            for member in ("property bool button: false", "property bool busy: false", "hoverEnabled: root.button",
                           "running: root.busy && glyph.visible", "duration: 900"):
                self.assertIn(member, source, str(pill))

    def test_ask_is_a_button_whose_glyph_turns_in_whole_turns(self):
        popup = self.source(*self.FRAME, "Popups", "PipelinesPopup.qml")
        self.assertRegex(popup, r'text: Theme\.relabel\("ASK"\)\n\s+detail: "\\uf021"[^\n]*\n\s+button: true\n\s+busy: root\.turning\n')
        self.assertRegex(popup, r"interval: 900\n\s+running: root\.turning\n\s+repeat: true\n")
        self.assertIn("Component.onCompleted: turning = PipelinesState.busy", popup)

    def test_the_other_cards_buttons_show_that_they_are_buttons(self):
        for card, count in (("CalendarPopup.qml", 3), ("TodoPopup.qml", 1)):
            self.assertEqual(self.source(*self.FRAME, "Popups", card).count("            button: true\n".replace("            ", "")), count, card)


if __name__ == "__main__":
    unittest.main()
