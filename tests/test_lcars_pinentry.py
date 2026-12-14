"""Pinentry tests: lcars/bin/lcars-pinentry spoken to as gpg-agent speaks to it, with a stand-in for its
card and stand-ins for the stock pinentry programs, and the card's rules
(lcars/quickshell/lcars/Pinentry/Answer.js) with node.

Run from the theme set's root directory: python3 -I -m unittest discover -s tests
The node tests are skipped when node is not installed. No gpg-agent, no Quickshell, and no real
pinentry is run. The made-up passphrase lives only in this process, the stand-ins, and the program's
own pipes and socket; the tests check that it reaches no file, command line, or environment.
"""

import json
import os
import re
import shutil
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.parse
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "lcars" / "bin" / "lcars-pinentry"
ANSWER = ROOT / "lcars" / "quickshell" / "lcars" / "Pinentry" / "Answer.js"
NODE = shutil.which("node")

PASSPHRASE = "correct horse battery"
ODD_PASSPHRASE = "correct horse\nbattery 100% über café ✓ \U0001F40E\r staple"
CANCELED = "ERR 83886179 Operation cancelled <Pinentry>"
TIMEOUT = "ERR 83886142 Timeout <Pinentry>"
NOT_CONFIRMED = "ERR 83886194 Not confirmed <Pinentry>"
UNKNOWN_OPTION = "ERR 83886254 Unknown option <Pinentry>"
UNKNOWN_COMMAND = "ERR 536871187 Unknown IPC command <User defined source 1>"

# The card's stand-in: notes its process id, command line, and environment, then joins the socket
# lcars-pinentry gave it to the test's control socket, both ways, until either end closes or
# lcars-pinentry tells it END, as it tells the card. While $FAKE/hold exists it waits before it
# joins lcars-pinentry's socket, so that a test can look at the socket first.
CARD = r"""#!{python} -I
import json, os, selectors, socket, sys, time
fake = os.environ["FAKE"]
with open(os.path.join(fake, "card-calls"), "a") as notes:
    notes.write(json.dumps({{"pid": os.getpid(), "argv": sys.argv, "env": dict(os.environ)}}) + "\n")
control = socket.socket(socket.AF_UNIX)
control.connect(os.path.join(fake, "control"))
while os.path.exists(os.path.join(fake, "hold")):
    time.sleep(0.02)
card = socket.socket(socket.AF_UNIX)
card.connect(os.environ["LCARS_PINENTRY_SOCKET"])
selector = selectors.DefaultSelector()
selector.register(card, selectors.EVENT_READ, control)
selector.register(control, selectors.EVENT_READ, card)
while True:
    for key, _ in selector.select():
        data = key.fileobj.recv(65536)
        if not data or (key.fileobj is card and data.startswith(b"END\n")):
            sys.exit(0)
        key.data.sendall(data)
"""

# A stock pinentry's stand-in: notes its name, command line, environment, and every line it gets
# in $FAKE/stock-lines, and answers as a stock pinentry would, with made-up data. With a quality
# bar set, GETPIN first asks gpg-agent about the quality and notes the answer's lines.
STOCK = r"""#!{python} -I
import json, os, sys
fake = os.environ["FAKE"]
name = os.path.basename(sys.argv[0])
def note(text):
    with open(os.path.join(fake, "stock-lines"), "a") as notes:
        notes.write(name + " " + text + "\n")
def say(text):
    sys.stdout.write(text + "\n")
    sys.stdout.flush()
note("ARGV " + json.dumps(sys.argv[1:]))
with open(os.path.join(fake, "stock-env"), "a") as notes:
    notes.write(json.dumps(dict(os.environ)) + "\n")
say("OK Pleased to meet you, process %d" % os.getpid())
quality = False
for line in sys.stdin:
    line = line.rstrip("\n")
    note(line)
    word = line.split(" ", 1)[0].upper()
    if word == "SETQUALITYBAR":
        quality = True
    if word == "OPTION" and "bogus" in line:
        say("ERR 83886254 Unknown option <Pinentry>")
    elif word == "GETPIN":
        if quality:
            say("INQUIRE QUALITY abc")
            for answer in sys.stdin:
                note("INQUIRY " + answer.rstrip("\n"))
                if answer.startswith(("END", "CAN")):
                    break
        say("S PIN_REPEATED")
        say("D stock%25answer")
        say("OK")
    elif word == "CONFIRM":
        say("ERR 83886194 Not confirmed <Pinentry>")
    elif word == "GETINFO":
        say("D " + name)
        say("OK")
    elif word == "BYE":
        say("OK closing connection")
        break
    else:
        say("OK")
"""

# Loads the library as QML would, without its pragma, and answers a list of [function, args...] calls
# read from stdin with the list of their results. A function argument is given as {"fn": source}.
HARNESS = r"""
const fs = require("fs");
const source = fs.readFileSync(process.argv[1], "utf8").replace(/^\.(pragma|import)\b.*$/gm, "");
const names = [...source.matchAll(/^function (\w+)/gm)].map(match => match[1]);
const lib = new Function(source + "\nreturn {" + names.join(",") + "};")();
const calls = JSON.parse(fs.readFileSync(0, "utf8"));
const value = arg => arg && typeof arg === "object" && "fn" in arg ? eval(arg.fn) : arg;
process.stdout.write(JSON.stringify(calls.map(([name, ...args]) => lib[name](...args.map(value)))));
"""


def tearDownModule():
    """`-I` ignores PYTHONDONTWRITEBYTECODE, so drop the cache that importing this module just wrote."""
    shutil.rmtree(Path(__file__).resolve().parent / "__pycache__", ignore_errors=True)


def encode(passphrase: str) -> str:
    """The card's answer, encoded as JavaScript's encodeURIComponent does."""
    return urllib.parse.quote(passphrase, safe="-_.!~*'()")


def data_lines(data: bytes) -> list[str]:
    """Data lines as libassuan writes them: % CR LF escaped, a line ended at 998 characters."""
    lines, line = [], b""
    for byte in data:
        if not line:
            line = b"D "
        line += b"%%%02X" % byte if byte in (0x25, 0x0D, 0x0A) else bytes([byte])
        if len(line) >= 998:
            lines.append(line.decode("utf-8", "surrogateescape"))
            line = b""
    if line:
        lines.append(line.decode("utf-8", "surrogateescape"))
    return lines


def alive(pid: int) -> bool:
    """Whether the process runs, as a zombie does not."""
    try:
        return not re.search(r"^State:\s+Z", Path("/proc/%d/status" % pid).read_text(), re.M)
    except OSError:
        return False


def ended(pid: int, within: float = 10) -> bool:
    """Whether the process has ended, or ends within `within` seconds."""
    deadline = time.monotonic() + within
    while alive(pid):
        if time.monotonic() > deadline:
            return False
        time.sleep(0.05)
    return True


class Control:
    """Plays the card behind its stand-in: takes the request, then follows `steps`: "up", "close", or
    bytes to send. The connection stays open after the steps until the test ends."""

    def __init__(self, path: Path, steps: list):
        self.path = path
        self.steps = steps
        self.requests = []
        self.server = socket.socket(socket.AF_UNIX)
        self.server.bind(str(path))
        self.server.listen(4)
        self.server.settimeout(30)
        self.conns = []
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()

    def run(self):
        try:
            conn, _ = self.server.accept()
        except OSError:
            return
        self.conns.append(conn)
        reader = conn.makefile("rb")
        line = reader.readline()
        if line:
            self.requests.append(json.loads(line))
        for step in self.steps:
            if step == "up":
                conn.sendall(b"UP\n")
            elif step == "close":
                conn.close()
                return
            elif isinstance(step, (int, float)):
                time.sleep(step)
            else:
                conn.sendall(step)

    def close(self):
        for conn in self.conns:
            try:
                conn.close()
            except OSError:
                pass
        self.server.close()
        self.path.unlink(missing_ok=True)


class Agent:
    """lcars-pinentry, spoken to as gpg-agent speaks to it."""

    def __init__(self, env: dict, args=(), umask=-1):
        self.process = subprocess.Popen([sys.executable, "-I", str(SCRIPT), *args], env=env, stdin=subprocess.PIPE,
                                        stdout=subprocess.PIPE, stderr=subprocess.PIPE, umask=umask)
        self.greeting = self.process.stdout.readline().decode().rstrip("\n")

    def send(self, line: str) -> list[str]:
        """Sends one line and returns the reply's lines, the last of them OK or ERR."""
        self.process.stdin.write(line.encode("utf-8") + b"\n")
        self.process.stdin.flush()
        reply = []
        while True:
            got = self.process.stdout.readline()
            if not got:
                reply.append("<end>")
                return reply
            reply.append(got.decode("utf-8", "surrogateescape").rstrip("\n"))
            if got.startswith((b"OK", b"ERR")):
                return reply

    def close(self) -> bytes:
        """Ends it as gpg-agent does, by closing its input, and returns what it wrote to stderr."""
        try:
            self.process.stdin.close()
        except OSError:
            pass
        try:
            self.process.wait(timeout=15)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        said = self.process.stderr.read()
        for stream in (self.process.stdout, self.process.stderr):
            stream.close()
        return said


class LcarsPinentry(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="lcars-pinentry-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.bin = self.tmp / "bin"
        self.fake = self.tmp / "fake"
        self.home = self.tmp / "home"
        self.runtime = self.tmp / "run"
        for path in (self.bin, self.fake, self.home):
            path.mkdir()
        self.runtime.mkdir(mode=0o700)
        self.wayland = socket.socket(socket.AF_UNIX)
        self.wayland.bind(str(self.runtime / "wayland-test"))
        self.addCleanup(self.wayland.close)
        self.card = self.tmp / "card"
        self.card.write_text(CARD.format(python=sys.executable))
        self.card.chmod(0o755)
        self.control = None
        self.agents = []

    def tearDown(self):
        for agent in self.agents:
            if not agent.process.stderr.closed:
                said = agent.close()
                self.assertNotIn(b"horse", said, "a passphrase went to stderr")
        if self.control is not None:
            self.control.close()
        self.check_no_secret()

    def stock(self, name="pinentry-curses"):
        path = self.bin / name
        path.write_text(STOCK.format(python=sys.executable))
        path.chmod(0o755)

    def env(self, **changes) -> dict:
        env = {"PATH": str(self.bin), "HOME": str(self.home), "FAKE": str(self.fake),
               "XDG_RUNTIME_DIR": str(self.runtime), "WAYLAND_DISPLAY": "wayland-test",
               "LCARS_PINENTRY_CARD": str(self.card), "LCARS_THEME_JSON": str(self.tmp / "none.json")}
        env.update(changes)
        return {key: value for key, value in env.items() if value is not None}

    def agent(self, steps=None, args=(), umask=-1, **changes) -> Agent:
        if steps is not None:
            self.control = Control(self.fake / "control", steps)
        agent = Agent(self.env(**changes), args, umask)
        self.agents.append(agent)
        return agent

    def card_calls(self) -> list[dict]:
        path = self.fake / "card-calls"
        return [json.loads(line) for line in path.read_text().splitlines()] if path.exists() else []

    def held_socket(self) -> Path:
        """The card's socket, once the stand-in card has been started and holds off joining it."""
        deadline = time.monotonic() + 10
        while not self.card_calls() and time.monotonic() < deadline:
            time.sleep(0.02)
        return Path(self.card_calls()[0]["env"]["LCARS_PINENTRY_SOCKET"])

    def stock_lines(self) -> list[str]:
        path = self.fake / "stock-lines"
        return path.read_text().splitlines() if path.exists() else []

    def check_no_secret(self):
        """The passphrases are in no file under the test's directories, nor in a stand-in's command line or environment."""
        secrets = [PASSPHRASE, ODD_PASSPHRASE, encode(PASSPHRASE), encode(ODD_PASSPHRASE), "horse battery"]
        for path in self.tmp.rglob("*"):
            if path.is_file() and not path.is_symlink():
                data = path.read_bytes()
                for secret in secrets:
                    self.assertNotIn(secret.encode("utf-8"), data, "%s holds a passphrase" % path)
        leftovers = [entry for entry in os.listdir(self.runtime) if entry.startswith("lcars-pinentry")]
        self.assertEqual(leftovers, [], "the socket's directory was left behind")

    # The greeting, and the requests that draw nothing.

    def test_greeting_and_bye(self):
        agent = self.agent()
        self.assertEqual(agent.greeting, "OK Pleased to meet you, process %d" % agent.process.pid)
        self.assertEqual(agent.send("NOP"), ["OK"])
        self.assertEqual(agent.send("BYE"), ["OK closing connection"])
        self.assertEqual(agent.process.wait(timeout=10), 0)

    def test_each_set_request_is_taken(self):
        agent = self.agent()
        for line in ("SETTITLE Unlock", "SETDESC Please enter%0Athe passphrase", "SETPROMPT _Passphrase:",
                     "SETERROR Bad passphrase", "SETOK _OK", "SETCANCEL _Cancel", "SETNOTOK _No",
                     "SETKEYINFO n/0123456789ABCDEF", "SETKEYINFO --clear", "SETREPEAT _Repeat:",
                     "SETREPEATERROR does not match", "SETREPEATOK match", "SETQUALITYBAR Quality:",
                     "SETQUALITYBAR_TT tip", "SETGENPIN _Suggest", "SETGENPIN_TT tip", "SETTIMEOUT 30",
                     "SETTIMEOUT", "CLEARPASSPHRASE n/0123", "RESET", "setdesc lower case"):
            with self.subTest(line=line):
                self.assertEqual(agent.send(line), ["OK"])

    def test_options_as_the_stock_programs_take_them(self):
        agent = self.agent()
        for line in ("OPTION grab", "OPTION no-grab", "OPTION --no-grab", "OPTION ttyname=/dev/pts/9",
                     "OPTION ttytype=xterm-256color", "OPTION lc-ctype=C.UTF-8", "OPTION lc-messages=C",
                     "OPTION allow-external-password-cache", "OPTION allow-emacs-prompt", "OPTION default-ok=_OK",
                     "OPTION default-cancel=_Cancel", "OPTION default-prompt=PIN:", "OPTION default-pwmngr=_Save",
                     "OPTION default-cf-visi=Really?", "OPTION default-tt-visi=Show", "OPTION default-tt-hide=Hide",
                     "OPTION default-capshint=Caps Lock is on", "OPTION invisible-char=*",
                     "OPTION touch-file=/nonexistent/S.gpg-agent", "OPTION owner=1/1000 elsewhere",
                     "OPTION display=:0", "OPTION display :1", "OPTION formatted-passphrase",
                     "OPTION formatted-passphrase-hint=Blanks%20are%20not%20part", "OPTION constraints-enforce",
                     "OPTION parent-wid=7", "OPTION ttyalert=none"):
            with self.subTest(line=line):
                self.assertEqual(agent.send(line), ["OK"])
        for line in ("OPTION default-yes=_Yes", "OPTION default-no=_No", "OPTION pinentry-user-data=x",
                     "OPTION putenv=WAYLAND_DISPLAY=wayland-1", "OPTION grab=1", "OPTION bogus"):
            with self.subTest(line=line):
                self.assertEqual(agent.send(line), [UNKNOWN_OPTION])
        syntax = "ERR 536871188 IPC syntax error <User defined source 1> - "
        self.assertEqual(agent.send("OPTION"), [syntax + "argument required"])
        self.assertEqual(agent.send("OPTION =x"), [syntax + "no option name given"])
        self.assertEqual(agent.send("OPTION -x"), [syntax + "option should not begin with one dash"])
        self.assertEqual(agent.send("OPTION display ="), [syntax + "option argument expected"])

    def test_getinfo(self):
        agent = self.agent(args=["--ttyname", "/dev/null", "--ttytype", "vt100", "--display=:3", "--timeout", "5"])
        self.assertEqual(agent.send("GETINFO flavor"), ["D lcars-pinentry", "OK"])
        self.assertEqual(agent.send("GETINFO version")[1:], ["OK"])
        self.assertEqual(agent.send("GETINFO pid"), ["D %d" % agent.process.pid, "OK"])
        info = os.stat("/dev/null")
        self.assertEqual(agent.send("GETINFO ttyinfo"), ["D /dev/null vt100 :3 %o/%d/%d %d/%d -" % (
            info.st_mode, info.st_uid, info.st_gid, os.geteuid(), os.getegid()), "OK"])
        self.assertEqual(agent.send("GETINFO FLAVOR"), ["ERR 83886360 IPC parameter error <Pinentry>"])
        self.assertEqual(agent.send("GETINFO"), ["ERR 83886360 IPC parameter error <Pinentry>"])

    def test_unknown_and_odd_lines(self):
        agent = self.agent()
        self.assertEqual(agent.send("FROB"), [UNKNOWN_COMMAND])
        self.assertEqual(agent.send("INPUT"), [UNKNOWN_COMMAND])
        self.assertEqual(agent.send("CANCEL"), ["ERR 536870981 Not implemented <User defined source 1>"])
        self.assertEqual(agent.send("  NOP"), ["ERR 536871188 IPC syntax error <User defined source 1> - leading white-space"])
        self.assertEqual(agent.send("D stray"), ["ERR 536870981 Not implemented <User defined source 1>"])
        # An empty line and a comment get no answer: the next answer is the NOP's.
        self.assertEqual(agent.send("\n# a comment\nnop"), ["OK"])
        help_lines = agent.send("HELP")
        self.assertEqual(help_lines[-1], "OK")
        self.assertIn("# GETPIN", help_lines)
        self.assertEqual(agent.send("GETINFO version\r")[-1], "OK")

    def test_a_line_too_long_ends_it(self):
        agent = self.agent()
        self.assertEqual(agent.send("SETDESC " + "a" * 993), ["OK"])
        self.assertEqual(agent.send("SETDESC " + "a" * 994), ["<end>"])
        self.assertIn(b"Line passed to IPC too long", agent.process.stderr.read())

    def test_it_takes_no_core_dump_and_cannot_be_read_by_its_peers(self):
        agent = self.agent()
        limits = Path("/proc/%d/limits" % agent.process.pid).read_text()
        self.assertRegex(limits, r"Max core file size\s+0\s+0")
        with self.assertRaises(PermissionError):
            Path("/proc/%d/environ" % agent.process.pid).read_bytes()

    def test_version_and_help(self):
        for flag in ("--version", "--help"):
            done = subprocess.run([sys.executable, "-I", str(SCRIPT), flag], capture_output=True, text=True,
                                  env=self.env(), timeout=30, stdin=subprocess.DEVNULL)
            self.assertEqual(done.returncode, 0)
            self.assertTrue(done.stdout.startswith("lcars-pinentry "))
        self.assertIn("--ttyname", done.stdout)

    # The card.

    def test_getpin_accepted(self):
        agent = self.agent(["up", ("PIN " + encode(PASSPHRASE) + "\n").encode()])
        agent.send("SETTITLE Unlock%20key")
        agent.send("SETDESC Please enter the passphrase%0Afor key acme/panel")
        agent.send("SETPROMPT _Passphrase:")
        agent.send("SETERROR Bad passphrase (try 2 of 3)")
        agent.send("OPTION default-ok=_OK")
        agent.send("SETCANCEL _Abort")
        self.assertEqual(agent.send("GETPIN"), ["D " + PASSPHRASE, "OK"])
        request = self.control.requests[0]
        self.assertEqual(request["kind"], "pin")
        self.assertEqual(request["title"], "Unlock key")
        self.assertEqual(request["description"], "Please enter the passphrase\nfor key acme/panel")
        self.assertEqual(request["prompt"], "Passphrase:")
        self.assertEqual(request["error"], "Bad passphrase (try 2 of 3)")
        self.assertEqual((request["ok"], request["cancel"], request["repeat"]), ("OK", "Abort", ""))
        # The card's socket was a private one, and it is gone; the card has ended.
        call = self.card_calls()[0]
        socket_dir = Path(call["env"]["LCARS_PINENTRY_SOCKET"]).parent
        self.assertEqual(socket_dir.parent, self.runtime)
        self.assertFalse(socket_dir.exists())
        self.assertTrue(ended(call["pid"]))
        self.assertEqual(call["env"]["QT_QPA_PLATFORM"], "wayland")

    def test_the_error_goes_after_a_getpin(self):
        agent = self.agent(["up", b"CANCEL\n"])
        agent.send("SETERROR Bad passphrase")
        agent.send("GETPIN")
        self.control.close()
        self.control = Control(self.fake / "control", ["up", b"CANCEL\n"])
        agent.send("GETPIN")
        self.assertEqual(self.control.requests[0]["error"], "")

    def test_getpin_cancelled(self):
        agent = self.agent(["up", b"CANCEL\n"])
        self.assertEqual(agent.send("GETPIN"), [CANCELED])

    def test_getpin_timed_out_ends_the_card(self):
        agent = self.agent(["up"])
        agent.send("SETTIMEOUT 1")
        started = time.monotonic()
        self.assertEqual(agent.send("GETPIN"), ["S ERROR pinentry.? 83886142 ", TIMEOUT])
        self.assertLess(time.monotonic() - started, 8)
        self.assertTrue(ended(self.card_calls()[0]["pid"]))

    def test_an_empty_passphrase_is_ok_without_data(self):
        agent = self.agent(["up", b"PIN \n"])
        self.assertEqual(agent.send("GETPIN"), ["OK"])

    def test_a_repeat_that_matched_says_so(self):
        agent = self.agent(["up", ("PIN " + encode(PASSPHRASE) + "\n").encode()])
        agent.send("SETREPEAT _Repeat:")
        agent.send("SETREPEATERROR Passphrases do not match")
        self.assertEqual(agent.send("GETPIN"), ["S PIN_REPEATED", "D " + PASSPHRASE, "OK"])
        request = self.control.requests[0]
        self.assertEqual((request["repeat"], request["repeatError"]), ("Repeat:", "Passphrases do not match"))
        # The repeat is for one GETPIN only.
        self.control.close()
        self.control = Control(self.fake / "control", ["up", b"CANCEL\n"])
        agent.send("GETPIN")
        self.assertEqual(self.control.requests[0]["repeat"], "")

    def test_escapes_both_ways(self):
        agent = self.agent(["up", ("PIN " + encode(ODD_PASSPHRASE) + "\n").encode()])
        agent.send("SETDESC 100%25 sure%0Aline two%2C%20%C3%BCber")
        reply = agent.send("GETPIN")
        self.assertEqual(self.control.requests[0]["description"], "100% sure\nline two, über")
        self.assertEqual(reply[-1], "OK")
        self.assertEqual(reply[:-1], data_lines(ODD_PASSPHRASE.encode("utf-8")))
        self.assertEqual(urllib.parse.unquote_to_bytes("".join(line[2:] for line in reply[:-1])),
                         ODD_PASSPHRASE.encode("utf-8"))

    def test_a_very_long_passphrase_is_cut_into_data_lines(self):
        long = (PASSPHRASE + " %\n") * 300
        agent = self.agent(["up", ("PIN " + encode(long) + "\n").encode()])
        reply = agent.send("GETPIN")
        self.assertEqual(reply[-1], "OK")
        self.assertGreater(len(reply), 5)
        self.assertEqual(reply[:-1], data_lines(long.encode("utf-8")))
        self.assertTrue(all(len(line) <= 1000 for line in reply))
        self.assertEqual(urllib.parse.unquote_to_bytes("".join(line[2:] for line in reply[:-1])), long.encode())

    def test_confirm_ok_not_ok_and_cancel(self):
        for answer, reply, notok in ((b"OK\n", ["OK"], ""), (b"NOTOK\n", [NOT_CONFIRMED], "_No"),
                                     (b"CANCEL\n", [CANCELED], "")):
            with self.subTest(answer=answer):
                agent = self.agent(["up", answer])
                agent.send("SETDESC Allow use of key acme/panel?")
                if notok:
                    agent.send("SETNOTOK " + notok)
                self.assertEqual(agent.send("CONFIRM --focus=ok"), reply)
                request = self.control.requests[0]
                self.assertEqual((request["kind"], request["focus"], request["notok"]),
                                 ("confirm", "ok", "No" if notok else ""))
                agent.close()
                self.control.close()

    def test_message_and_one_button_answer_ok_however_shut(self):
        for command in ("MESSAGE", "CONFIRM --one-button"):
            with self.subTest(command=command):
                agent = self.agent(["up", b"CANCEL\n"])
                self.assertEqual(agent.send(command), ["OK"])
                self.assertEqual(self.control.requests[0]["kind"], "message")
                agent.close()
                self.control.close()

    def test_the_owner_is_named_when_it_is_on_this_machine(self):
        agent = self.agent(["up", b"CANCEL\n"])
        agent.send("OPTION owner=%d/%d %s" % (os.getpid(), os.getuid(), os.uname().nodename))
        agent.send("GETPIN")
        name = Path("/proc/%d/comm" % os.getpid()).read_text().strip()
        self.assertEqual(self.control.requests[0]["owner"], "%s [%d]" % (name, os.getpid()))

    def test_the_agent_hanging_up_ends_the_card_and_leaves_nothing(self):
        agent = self.agent(["up"])
        agent.process.stdin.write(b"GETPIN\n")
        agent.process.stdin.flush()
        deadline = time.monotonic() + 10
        while not self.control.requests and time.monotonic() < deadline:
            time.sleep(0.05)
        self.assertTrue(self.control.requests)
        time.sleep(0.3)
        agent.process.stdin.close()
        self.assertEqual(agent.process.wait(timeout=10), 0)
        self.assertTrue(ended(self.card_calls()[0]["pid"]))
        self.assertEqual([entry for entry in os.listdir(self.runtime) if entry.startswith("lcars-pinentry")], [])

    def test_a_signal_ends_the_card_and_leaves_nothing(self):
        agent = self.agent(["up"])
        agent.process.stdin.write(b"GETPIN\n")
        agent.process.stdin.flush()
        deadline = time.monotonic() + 10
        while not self.control.requests and time.monotonic() < deadline:
            time.sleep(0.05)
        agent.process.terminate()
        agent.process.wait(timeout=10)
        self.assertTrue(ended(self.card_calls()[0]["pid"]))

    def test_a_socket_left_by_a_killed_one_is_swept(self):
        stale = self.runtime / "lcars-pinentry.999999999.abc"
        stale.mkdir(mode=0o700)
        agent = self.agent(["up", b"CANCEL\n"])
        agent.send("GETPIN")
        self.assertFalse(stale.exists())

    def test_a_stranger_on_the_socket_is_turned_away(self):
        """A process of the same user that is not the card, nor started by it, gets nothing and is shut out.
        The check of the peer's user is not tested: a process of another user needs root to make."""
        (self.fake / "hold").touch()
        agent = self.agent(["up", b"CANCEL\n"])
        agent.send("SETDESC Unlock the key")
        agent.process.stdin.write(b"GETPIN\n")
        agent.process.stdin.flush()
        stranger = socket.socket(socket.AF_UNIX)
        self.addCleanup(stranger.close)
        stranger.settimeout(10)
        stranger.connect(str(self.held_socket()))
        self.assertEqual(stranger.recv(65536), b"", "the request went to a stranger")
        # The card still gets the request, and answers it.
        (self.fake / "hold").unlink()
        self.assertEqual(agent.process.stdout.readline().decode().rstrip("\n"), CANCELED)
        self.assertEqual(self.control.requests[0]["description"], "Unlock the key")

    def test_the_socket_and_its_directory_are_private(self):
        """While the card is awaited, the socket is 0600 and its directory 0700, whatever the umask."""
        (self.fake / "hold").touch()
        agent = self.agent(["up", b"CANCEL\n"], umask=0)
        agent.process.stdin.write(b"GETPIN\n")
        agent.process.stdin.flush()
        path = self.held_socket()
        info = path.stat()
        self.assertTrue(stat.S_ISSOCK(info.st_mode))
        self.assertEqual(oct(stat.S_IMODE(info.st_mode)), oct(0o600))
        self.assertEqual(oct(stat.S_IMODE(path.parent.stat().st_mode)), oct(0o700))
        self.assertEqual(path.parent.parent, self.runtime)
        (self.fake / "hold").unlink()
        self.assertEqual(agent.process.stdout.readline().decode().rstrip("\n"), CANCELED)

    def test_a_runtime_directory_others_can_reach_takes_the_fallback(self):
        """A runtime directory with any permission for its group or for others gets no socket: no card is started.
        The check of the directory's owner is not tested: a directory of another user needs root to make."""
        self.stock()
        for mode in (0o755, 0o750, 0o701, 0o777):
            with self.subTest(mode=oct(mode)):
                self.runtime.chmod(mode)
                try:
                    agent = self.agent()
                    self.assertEqual(agent.send("GETPIN"), ["S PIN_REPEATED", "D stock%25answer", "OK"])
                    agent.close()
                finally:
                    self.runtime.chmod(0o700)
                self.assertEqual(self.card_calls(), [])
                self.assertEqual([entry for entry in os.listdir(self.runtime) if entry.startswith("lcars-pinentry")], [])

    # Falling back on a stock pinentry.

    def test_without_a_display_the_stock_pinentry_answers(self):
        self.stock()
        agent = self.agent(WAYLAND_DISPLAY=None)
        self.assertEqual(agent.send("GETPIN"), ["S PIN_REPEATED", "D stock%25answer", "OK"])
        self.assertEqual(self.card_calls(), [])
        # From then on every request goes to it.
        self.assertEqual(agent.send("GETINFO flavor"), ["D pinentry-curses", "OK"])
        self.assertEqual(agent.send("CONFIRM"), [NOT_CONFIRMED])
        self.assertEqual(agent.send("BYE"), ["OK closing connection"])
        self.assertEqual(agent.process.wait(timeout=10), 0)

    def test_what_it_was_told_is_replayed_in_order(self):
        self.stock()
        agent = self.agent(args=["--ttyname", "/dev/null", "--display", ":0"], WAYLAND_DISPLAY=None)
        told = ["OPTION ttyname=/dev/pts/9", "OPTION bogus", "SETDESC Enter it%0Anow", "GETINFO flavor",
                "SETPROMPT PIN:", "RESET", "SETTITLE Unlock", "SETTIMEOUT 30", "OPTION default-ok=_OK"]
        for line in told:
            agent.send(line)
        agent.send("GETPIN")
        lines = [line.split(" ", 1)[1] for line in self.stock_lines()]
        self.assertEqual(lines[0], "ARGV " + json.dumps(["--ttyname", "/dev/null", "--display", ":0"]))
        self.assertEqual(lines[1:], ["OPTION ttyname=/dev/pts/9", "SETDESC Enter it%0Anow", "SETPROMPT PIN:", "RESET",
                                     "SETTITLE Unlock", "SETTIMEOUT 30", "OPTION default-ok=_OK", "GETPIN"])

    def test_a_card_that_dies_hands_the_request_to_the_stock_pinentry(self):
        self.stock()
        agent = self.agent(["close"])
        self.assertEqual(agent.send("GETPIN"), ["S PIN_REPEATED", "D stock%25answer", "OK"])
        self.assertEqual(len(self.card_calls()), 1)
        self.assertEqual(self.stock_lines()[-1], "pinentry-curses GETPIN")

    def test_a_card_that_is_never_up_hands_the_request_on(self):
        self.stock()
        agent = self.agent([])
        started = time.monotonic()
        self.assertEqual(agent.send("CONFIRM"), [NOT_CONFIRMED])
        self.assertGreater(time.monotonic() - started, 7)
        self.assertTrue(ended(self.card_calls()[0]["pid"]))

    def test_the_token_names_the_stock_pinentry(self):
        self.stock("pinentry-curses")
        self.stock("my-pinentry")
        theme = self.tmp / "theme.json"
        theme.write_text(json.dumps({"pinentry": {"fallback": "my-pinentry"}}))
        agent = self.agent(WAYLAND_DISPLAY=None, LCARS_THEME_JSON=str(theme))
        agent.send("GETPIN")
        self.assertTrue(self.stock_lines()[0].startswith("my-pinentry "))

    def test_an_inquiry_of_the_stock_pinentry_is_passed_both_ways(self):
        self.stock()
        agent = self.agent(WAYLAND_DISPLAY=None)
        agent.send("SETQUALITYBAR")
        agent.process.stdin.write(b"GETPIN\n")
        agent.process.stdin.flush()
        self.assertEqual(agent.process.stdout.readline(), b"INQUIRE QUALITY abc\n")
        agent.process.stdin.write(b"D 42\nEND\n")
        agent.process.stdin.flush()
        self.assertEqual([agent.process.stdout.readline() for _ in range(3)],
                         [b"S PIN_REPEATED\n", b"D stock%25answer\n", b"OK\n"])
        self.assertEqual([line for line in self.stock_lines() if " INQUIRY " in line],
                         ["pinentry-curses INQUIRY D 42", "pinentry-curses INQUIRY END"])

    def test_with_no_stock_pinentry_the_request_fails_plainly(self):
        agent = self.agent(WAYLAND_DISPLAY=None)
        self.assertEqual(agent.send("GETPIN"), ["ERR 83886165 No pinentry <Pinentry>"])

    def test_the_passphrase_is_in_no_command_line_or_environment(self):
        agent = self.agent(["up", ("PIN " + encode(ODD_PASSPHRASE) + "\n").encode()])
        agent.send("GETPIN")
        for call in self.card_calls():
            text = json.dumps(call)
            for secret in (PASSPHRASE, "horse", encode(ODD_PASSPHRASE)):
                self.assertNotIn(secret, text)


@unittest.skipUnless(NODE, "node is not installed")
class Answer(unittest.TestCase):
    def calls(self, *calls):
        done = subprocess.run([NODE, "-e", HARNESS, str(ANSWER)], input=json.dumps(calls),
                              capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def request(self, **fields):
        return dict({"kind": "pin", "repeat": "", "ok": "", "cancel": "", "notok": "", "focus": ""}, **fields)

    def test_a_request_is_parsed_with_every_field(self):
        raw = json.dumps({"kind": "confirm", "description": "d", "repeat": "ignored for a confirm", "ok": 3})
        parsed, bad, junk = self.calls(["parse", raw], ["parse", json.dumps({"kind": "steal"})], ["parse", "{not json"])
        self.assertEqual(parsed["kind"], "confirm")
        self.assertEqual((parsed["description"], parsed["repeat"], parsed["ok"]), ("d", "", ""))
        self.assertEqual(set(parsed), {"kind", "title", "description", "prompt", "error", "ok", "cancel", "notok",
                                       "repeat", "repeatError", "focus", "owner"})
        self.assertIsNone(bad)
        self.assertIsNone(junk)

    def test_buttons_and_where_the_keys_start(self):
        words = {"fn": "name => name.toUpperCase()"}
        pin, confirm, three, message = self.calls(
            ["buttons", self.request(), words],
            ["buttons", self.request(kind="confirm", ok="Yes"), words],
            ["buttons", self.request(kind="confirm", notok="No"), words],
            ["buttons", self.request(kind="message"), words])
        self.assertEqual(pin, [{"role": "cancel", "text": "CANCEL"}, {"role": "ok", "text": "OK"}])
        self.assertEqual(confirm, [{"role": "cancel", "text": "CANCEL"}, {"role": "ok", "text": "Yes"}])
        self.assertEqual([b["role"] for b in three], ["cancel", "notok", "ok"])
        self.assertEqual(message, [{"role": "ok", "text": "OK"}])
        self.assertEqual(self.calls(["firstFocus", self.request()], ["firstFocus", self.request(kind="confirm")],
                                    ["firstFocus", self.request(kind="confirm", focus="ok")],
                                    ["firstFocus", self.request(kind="message")]),
                         ["field", "cancel", "ok", "ok"])

    def test_enter_moves_to_an_empty_repeat_and_else_accepts(self):
        self.assertEqual(self.calls(["enter", False, True, True], ["enter", False, True, False],
                                    ["enter", True, True, False], ["enter", False, False, True]),
                         ["next", "accept", "accept", "accept"])

    def test_a_repeat_that_does_not_match_is_not_sent(self):
        repeat = self.request(repeat="Repeat:")
        self.assertEqual(self.calls(["accept", repeat, PASSPHRASE, PASSPHRASE + " "],
                                    ["accept", repeat, PASSPHRASE, ""],
                                    ["accept", repeat, PASSPHRASE, PASSPHRASE],
                                    ["accept", self.request(), PASSPHRASE, ""]),
                         ["", "", "PIN " + encode(PASSPHRASE), "PIN " + encode(PASSPHRASE)])

    def test_the_answer_decodes_to_the_passphrase(self):
        for passphrase in (PASSPHRASE, ODD_PASSPHRASE, "", "%%41", "a+b c"):
            with self.subTest(passphrase=passphrase):
                line = self.calls(["pinLine", passphrase])[0]
                self.assertTrue(line.startswith("PIN "))
                self.assertNotIn("\n", line)
                self.assertEqual(urllib.parse.unquote_to_bytes(line[4:]), passphrase.encode("utf-8"))
        self.assertEqual(self.calls(["pinLine", {"fn": "'a\\ud800b'"}]), [""])

    def test_role_lines_and_dots(self):
        self.assertEqual(self.calls(["roleLine", "ok"], ["roleLine", "notok"], ["roleLine", "cancel"],
                                    ["roleLine", "junk"]), ["OK", "NOTOK", "CANCEL", "CANCEL"])
        self.assertEqual(self.calls(["dots", 3, 40], ["dots", 90, 40], ["dots", 0, 40]), [3, 40, 0])


if __name__ == "__main__":
    unittest.main()
