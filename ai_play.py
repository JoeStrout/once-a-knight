#!/usr/bin/env python3
"""ai_play.py -- have an OpenAI model playtest the game, as an outside player.

The model sees only what the game prints: no source, design doc or
walkthroughs.  Each run gets its own folder, playtests/DATE-seedN/:

  transcript.txt   the whole session, with the model's thoughts and complaints,
                   and the leads it adds and closes
  commands.txt     the commands alone; replay them with
                     TA_LOG=0 SESSION=playtests/.../commands.txt ./play.sh --transcript
                   (with OAK_BROOCH_VALUE=N in front, if you used --brooch-value)
  log.txt          the game's playtest log: FAILED commands and the model's NOTEs
  review.md        the model's closing critique
  state.json       what --resume needs to carry on

Usage:
  ./ai_play.py --list-models
  ./ai_play.py [--model NAME] [--seed N] [--turns N] [--max-tokens N]
               [--brooch-value N]
  ./ai_play.py --resume [FOLDER] [--turns N] [--max-tokens N]

The game can't quite be won on what the brooch normally sells for (45) without
the McSlop mini-game, which needs Mini Micro; --brooch-value 60 makes up for that.

--resume carries on a run that hit a limit, was interrupted, or lost the API
(by default the latest): it replays the commands so far, and gives the model
back its notes, leads and recent history.  --turns and --max-tokens then count from
there.  It refuses if the game has changed so that the replay ends differently.

The API key comes from OPENAI_API_KEY, or else the file ~/.config/openai-oak-test-key
(or --key-file).  Needs only the Python standard library.
"""

import argparse
import datetime
import hashlib
import json
import os
import pathlib
import re
import select
import ssl
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

HERE = pathlib.Path(__file__).resolve().parent
KEEP_MAX = 100    # when the history reaches this many turns...
KEEP_MIN = 50     # ...cut it to this many (rarely, so prompt caching works)
LEADS_EVERY = 25  # show the model its list of open leads every so many turns

SYSTEM_PROMPT = """\
You are playtesting a text adventure game, in the style of the Infocom
classics, that you have never seen before.  Play it as a curious, reasonably
experienced player would: read closely, explore, examine things, talk to
people, experiment, and try to win.  Type HELP in the game if you need it.

You see exactly what the game prints.  Each turn, reply with:
- thought: a sentence or two on what you make of things and what you are trying.
- command: the one line to type into the game.
- complaint: null, unless the game's last response showed a real problem: a
  bug, a typo, a contradiction, confusing text, an unfair puzzle, or a
  reasonable command it failed to understand (say what you expected).
  Being stuck or dying is not in itself a problem.
- notes: null, or a complete replacement for your notes page.  Older turns will
  drop out of your view, and then these notes are all you have of them, so
  rewrite them at least every ten turns or so: the map (rooms and exits), your
  inventory, people, clues, and what you have already tried.
- new_leads: things to come back to, one short line each, or an empty list:
  every unsolved puzzle, unexplored exit, hint, unexplained object, or idea you
  mean to try later.  When you die, add one saying how and where, and what
  might have saved you.  We number them and keep them for you, word for word,
  and show you the open ones from time to time; so put them here, not in notes.
- closed_leads: the numbers of leads that are now solved or used up, or an empty
  list.  If a RESTORE undoes a solution, add the lead again.

The game can kill you without warning in several places, so use the SAVE
command periodically, and before trying anything that looks risky.  RESTORE
takes you back to your last save.

Judge the game honestly; do not be polite about it.  If you die, restore or
restart and carry on.  Do not quit unless you have won."""

REVIEW_PROMPT = """\
The session is over ({reason}).  Write your playtest review for the author, in
Markdown.  Cover: how far you got and where you were stuck; bugs and
contradictions; reasonable commands the game rejected; puzzles that seemed
unfair or underclued, and any that were especially good; the writing and
humor; and the three changes you would make first.  Be specific, quote the
game where it helps, and do not guess about parts you did not see.

Your notes page:
{notes}

Your open leads:
{leads}

Complaints you made along the way:
{complaints}

Commands the game did not understand, and your notes, from its own log:
{log}"""

REPLY_SCHEMA = {
    "type": "object",
    "properties": {
        "thought": {"type": "string"},
        "command": {"type": "string"},
        "complaint": {"type": ["string", "null"]},
        "notes": {"type": ["string", "null"]},
        "new_leads": {"type": "array", "items": {"type": "string"}},
        "closed_leads": {"type": "array", "items": {"type": "integer"}},
    },
    "required": ["thought", "command", "complaint", "notes", "new_leads",
                 "closed_leads"],
    "additionalProperties": False,
}


class Stop(Exception):
    """Ends the run; the message says why."""


def one_line(s):
    """Plain, single-line text: no control characters or typographic quotes."""
    for fancy, plain in (("\u2018", "'"), ("\u2019", "'"), ("\u201c", '"'),
                         ("\u201d", '"'), ("\u2212", "-"), ("\u2014", "--")):
        s = s.replace(fancy, plain)
    return " ".join(re.sub(r"[\x00-\x1f\x7f-\x9f]", " ", s).split())


class Game:
    """The game, running as a live process."""

    def __init__(self, seed, brooch_value, log_path, save_dir, timeout=15):
        env = dict(os.environ, TA_FAST="1", TA_SEED=str(seed),
                   TA_LOG=str(log_path), TA_SAVEDIR=str(save_dir))
        env.pop("OPENAI_API_KEY", None)
        env.pop("OAK_BROOCH_VALUE", None)
        if brooch_value is not None:
            env["OAK_BROOCH_VALUE"] = str(brooch_value)
        self.timeout = timeout
        self.over = False
        self.proc = subprocess.Popen(
            ["miniscript", "game.ms"], cwd=HERE / "oak-ms", env=env,
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT)

    def read(self):
        """Return what the game prints, up to its next request for input."""
        fd = self.proc.stdout.fileno()
        data = b""
        deadline = time.monotonic() + self.timeout
        while True:
            # Once we have what looks like a prompt, wait only a moment, to be
            # sure that no more is coming.
            ready = re.search(rb"(^|\n)>$|\[Press Return[^\]]*\]$|\[Y/N\]\? $", data)
            wait = 0.05 if ready else deadline - time.monotonic()
            if wait <= 0 or not select.select([fd], [], [], wait)[0]:
                if ready:
                    break
                self.close()
                data += b"\n[ai_play: no prompt from the game; killed it]\n"
                break
            chunk = os.read(fd, 65536)
            if not chunk:
                self.over = True
                break
            data += chunk
        return data.decode("utf-8", "replace")

    def send(self, line):
        try:
            self.proc.stdin.write((line + "\n").encode())
            self.proc.stdin.flush()
        except BrokenPipeError:
            self.over = True
            return ""
        return self.read()

    def close(self):
        self.over = True
        if self.proc.poll() is None:
            self.proc.kill()
        self.proc.wait()


class Api:
    """Just enough of an OpenAI client."""

    def __init__(self, key, base_url, model, effort):
        self.key, self.base = key, base_url.rstrip("/")
        self.model, self.effort = model, effort
        self.tokens_in = self.tokens_cached = self.tokens_out = 0
        # Python from python.org may have no certificates of its own.
        paths = ssl.get_default_verify_paths()
        cafile = None
        if not (paths.cafile or paths.capath) and os.path.exists("/etc/ssl/cert.pem"):
            cafile = "/etc/ssl/cert.pem"
        self.ssl = ssl.create_default_context(cafile=cafile)

    @property
    def tokens(self):
        return self.tokens_in + self.tokens_out

    def request(self, path, body=None):
        data = None if body is None else json.dumps(body).encode()
        for attempt in range(6):
            req = urllib.request.Request(self.base + path, data=data, headers={
                "Authorization": "Bearer " + self.key,
                "Content-Type": "application/json"})
            delay = 2 ** (attempt + 1)
            try:
                with urllib.request.urlopen(req, timeout=300, context=self.ssl) as r:
                    return json.load(r)
            except urllib.error.HTTPError as e:
                text = e.read().decode("utf-8", "replace").replace(self.key, "[key]")
                problem = f"API error {e.code}: {text}"
                if "insufficient_quota" in text or (e.code != 429 and e.code < 500):
                    raise Stop(problem)
                try:
                    delay = min(120, max(delay, float(e.headers.get("Retry-After", 0))))
                except ValueError:
                    pass
            except (OSError, json.JSONDecodeError) as e:
                problem = f"API connection problem: {e}"
            if attempt < 5:
                print(f"[{problem.splitlines()[0]}; retrying in {delay:g}s]",
                      file=sys.stderr)
                time.sleep(delay)
        raise Stop(problem)

    def chat(self, messages, schema=None):
        body = {"model": self.model, "messages": messages}
        if self.effort:
            body["reasoning_effort"] = self.effort
        if schema:
            body["response_format"] = {"type": "json_schema", "json_schema": {
                "name": "turn", "strict": True, "schema": schema}}
        reply = self.request("/chat/completions", body)
        usage = reply.get("usage") or {}
        self.tokens_in += usage.get("prompt_tokens", 0)
        self.tokens_out += usage.get("completion_tokens", 0)
        self.tokens_cached += (usage.get("prompt_tokens_details") or {}).get(
            "cached_tokens", 0)
        message = reply["choices"][0]["message"]
        return message.get("content") or "", message.get("refusal")


class Playtest:
    def __init__(self, api, args, folder, save_dir, state=None):
        self.api, self.args, self.folder = api, args, folder
        self.save_dir = save_dir
        self.notes, self.complaints = "", []
        self.trimmed_notes = None   # the notes when the history was last cut
        self.leads = {}             # the model's open leads: number -> text
        self.next_lead = 1
        self.history = []           # [game text, the model's raw reply] pairs
        self.turn = 0
        self.sent = []              # every line sent to the game, but comments
        self.output_hash = hashlib.sha256()     # of all it printed in reply
        self.last_output = ""
        self.saved = state          # the state as last written to state.json
        self.transcript = open(folder / "transcript.txt", "a", buffering=1)
        self.game = Game(args.seed, args.brooch_value, folder / "log.txt", save_dir)

    def show(self, text):
        self.transcript.write(text)
        sys.stdout.write(text)
        sys.stdout.flush()

    def exchange(self, line=None):
        """Send one line (None: just started), and return what it prints."""
        if line is None:
            text = self.game.read()
        else:
            self.sent.append(line)
            text = self.game.send(line)
        self.output_hash.update(text.encode())
        self.last_output = text
        return text

    def game_turn(self, line=None):
        """Send a line (None: just started), and press Return as needed."""
        text = self.exchange(line)
        while not self.game.over and re.search(r"\[Press Return[^\]]*\]$", text):
            text += "\n" + self.exchange("")
        return text

    def save(self, text, ended=False):
        """Record everything --resume needs; text is what the model sees next."""
        self.saved = {
            "seed": self.args.seed, "brooch_value": self.args.brooch_value,
            "model": self.args.model, "effort": self.args.effort,
            "turn": self.turn, "ended": ended, "text": text,
            "notes": self.notes, "trimmed_notes": self.trimmed_notes,
            "leads": dict(self.leads), "next_lead": self.next_lead,
            # (copies, since the next turn, maybe unfinished, adds to these)
            "complaints": self.complaints[:], "history": self.history[:],
            "sent": self.sent[:], "last_output": self.last_output,
            "output_hash": self.output_hash.hexdigest()}
        self.write_state()

    def write_state(self):
        if not self.saved:
            return
        self.saved["tokens"] = [self.api.tokens_in, self.api.tokens_cached,
                                self.api.tokens_out]
        (self.folder / "commands.txt").write_text(
            "".join(line + "\n" for line in self.saved["sent"]))
        (self.folder / "commands.seed").write_text(f"{self.args.seed}\n")
        # Replace the file in one step, so a crash can't leave half of one.
        temp = self.folder / "state.json.new"
        temp.write_text(json.dumps(self.saved))
        temp.replace(self.folder / "state.json")

    def restore(self):
        """Bring the game and ourselves back to the saved state."""
        state = self.saved
        self.exchange()
        for line in state["sent"]:
            if self.game.over:
                break
            self.exchange(line)
        if self.game.over or self.last_output != state["last_output"]:
            raise Stop("can't resume: the game has changed, and replaying the "
                       "commands no longer ends in the same place")
        if self.output_hash.hexdigest() != state["output_hash"]:
            print("[warning: the game has changed since this run; some earlier "
                  "replies came out differently]", file=sys.stderr)
        for name in ("turn", "notes", "trimmed_notes", "complaints", "history"):
            setattr(self, name, state[name])
        # (JSON turns the numbers into strings; runs before leads have none)
        self.leads = {int(n): s for n, s in state.get("leads", {}).items()}
        self.next_lead = state.get("next_lead", 1)
        return state["text"]

    def list_leads(self):
        return "\n".join(f"{n}. {s}" for n, s in self.leads.items())

    def update_leads(self, move):
        """Close and add leads as the model asks.  Return what to tell it."""
        said = []
        closed = [n for n in move.get("closed_leads") or [] if n in self.leads]
        for n in closed:
            self.show(f"    [LEAD {n} CLOSED: {self.leads.pop(n)}]\n")
        if closed:
            said.append("closed " + ", ".join(map(str, closed)))
        added = []
        for lead in move.get("new_leads") or []:
            lead = one_line(lead)
            if not lead or lead in self.leads.values():
                continue
            self.leads[self.next_lead] = lead
            self.show(f"    [LEAD {self.next_lead}: {lead}]\n")
            added.append(str(self.next_lead))
            self.next_lead += 1
        if added:
            said.append("added " + ", ".join(added))
        note = f"[Leads: {'; '.join(said)}.]\n" if said else ""
        if self.turn % LEADS_EVERY == 0 and self.leads:
            note += "[Your open leads:\n" + self.list_leads() + "]\n"
        return note

    def messages(self, text=None):
        if len(self.history) >= KEEP_MAX:
            self.history = self.history[-KEEP_MIN:]
            self.trimmed_notes = self.notes
        msgs = [{"role": "system", "content": SYSTEM_PROMPT}]
        if self.trimmed_notes is not None:
            msgs.append({"role": "user", "content":
                "[Earlier turns are no longer shown.  Your notes page as of "
                "the cut:]\n" + (self.trimmed_notes or "(empty)")})
        for shown, reply in self.history:
            msgs.append({"role": "user", "content": shown})
            msgs.append({"role": "assistant", "content": reply})
        if text is not None:
            msgs.append({"role": "user", "content": text})
        return msgs

    def ask(self, text):
        """Return the model's next move, as a dictionary."""
        msgs = self.messages(text)
        for _ in range(3):
            raw, refusal = self.api.chat(msgs, REPLY_SCHEMA)
            try:
                move = json.loads(raw)
                move["command"], move["thought"]     # must be there
                self.history.append([text, raw])
                return move
            except (ValueError, KeyError, TypeError):
                problem = refusal or raw or "empty reply"
        raise Stop(f"no usable reply from the model: {one_line(problem)[:300]}")

    def play(self):
        if self.saved:
            text = self.restore()
            self.show(f"\n[Resumed after turn {self.turn}]\n\n")
        else:
            text = self.game_turn()
            self.save(text)
        self.show(text)
        last_turn = self.turn + self.args.turns
        last_token = self.api.tokens + self.args.max_tokens
        while not self.game.over:
            if self.turn >= last_turn:
                raise Stop(f"reached the limit of {self.args.turns} turns")
            if self.api.tokens >= last_token:
                raise Stop(f"reached the limit of {self.args.max_tokens} tokens")
            move = self.ask(text)
            self.turn += 1
            command = one_line(move["command"]).lstrip("> ")
            complaint = one_line(move.get("complaint") or "")
            self.notes = move.get("notes") or self.notes
            self.show(f"\n\n    [{self.turn}: {one_line(move['thought'])}]\n")
            if complaint:
                self.show(f"    [COMPLAINT: {complaint}]\n")
                self.complaints.append(f"turn {self.turn}: {complaint}")
                # Also put it in the game's log, which adds the room and the
                # last command.  (After a death, the game isn't taking notes.)
                if "RESTART from the beginning, or QUIT?" not in " ".join(text.split()):
                    self.game.send("* " + complaint)
                    if self.game.over:
                        break
            leads_note = self.update_leads(move)
            self.show(f"\n>{command}\n")
            if re.search(r"\bcheat\b", command, re.I):
                text = "[That command is off limits to playtesters.]\n\n>"
            elif command.startswith("*"):
                text = "[Use the complaint field for comments.]\n\n>"
            else:
                text = self.game_turn(command)
            self.show(text)
            if not self.game.over:
                if leads_note:      # (for the model; not from the game)
                    text = leads_note + "\n" + text
                self.save(text)
        code = self.game.proc.wait()
        if re.search(r"(Runtime|Compiler) Error|\[ai_play:", text) or code != 0:
            # (state.json is still from the turn before, so after a fix, the
            # run can be resumed there)
            raise Stop("THE GAME CRASHED OR HUNG; see the end of transcript.txt")
        self.save(text, ended=True)
        raise Stop("the game ended")

    def review(self, reason):
        log = self.folder / "log.txt"
        prompt = REVIEW_PROMPT.format(
            reason=reason, notes=self.notes or "(none)",
            leads=self.list_leads() or "(none)",
            complaints="\n".join(self.complaints) or "(none)",
            log=log.read_text() if log.exists() else "(empty)")
        text, refusal = self.api.chat(self.messages(prompt))
        brooch = ""
        if self.args.brooch_value is not None:
            brooch = f"brooch worth {self.args.brooch_value}, "
        header = (f"# Playtest review\n\nModel {self.args.model}, seed "
                  f"{self.args.seed}, {brooch}{self.turn} turns; {reason}.\n\n")
        (self.folder / "review.md").write_text(header + (text or refusal or "") + "\n")


def get_key(path):
    key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not key and path.exists():
        key = path.read_text().strip()
        if path.stat().st_mode & 0o077:
            print(f"[warning: others can read {path}; run chmod 600 on it]",
                  file=sys.stderr)
    if not key:
        sys.exit(f"ai_play.py: set OPENAI_API_KEY, or put the key in {path}")
    return key


def load_run(which):
    """Return (folder, state) of the run to resume: a folder, or "latest"."""
    if which == "latest":
        found = sorted((HERE / "playtests").glob("*/state.json"))
        if not found:
            sys.exit("ai_play.py: there's no run that can be resumed")
        folder = found[-1].parent
    else:
        folder = pathlib.Path(which).resolve()
    try:
        state = json.loads((folder / "state.json").read_text())
    except (OSError, ValueError) as e:
        sys.exit(f"ai_play.py: can't resume {folder}: {e}")
    if state["ended"]:
        sys.exit(f"ai_play.py: the game in {folder} is over; start a new run")
    return folder, state


def main():
    p = argparse.ArgumentParser(
        description="Have an OpenAI model playtest the game.")
    p.add_argument("--model", help="default chat-latest")
    p.add_argument("--list-models", action="store_true",
                   help="list the models your key can use, and exit")
    p.add_argument("--seed", type=int, help="random seed (default 1)")
    p.add_argument("--brooch-value", type=int, metavar="N",
                   help="what the brooch sells for (default: the game's own)")
    p.add_argument("--resume", nargs="?", const="latest", metavar="FOLDER",
                   help="carry on an earlier run (default: the latest)")
    p.add_argument("--turns", type=int, default=50, help="default 50")
    p.add_argument("--max-tokens", type=int, default=1_000_000,
                   help="stop playing after this many tokens, in and out "
                        "together (default 1000000); the review comes on top")
    p.add_argument("--effort", help="reasoning effort, for models that take it")
    p.add_argument("--no-review", action="store_true")
    p.add_argument("--key-file", type=pathlib.Path,
                   default=pathlib.Path.home() / ".config/openai-oak-test-key")
    p.add_argument("--api-url", default="https://api.openai.com/v1")
    args = p.parse_args()

    state = None
    if args.resume:
        if args.seed is not None or args.brooch_value is not None:
            p.error("--resume keeps the run's own --seed and --brooch-value")
        folder, state = load_run(args.resume)
        args.seed, args.brooch_value = state["seed"], state["brooch_value"]
        args.model = args.model or state["model"]
        args.effort = args.effort or state["effort"]
    args.seed = 1 if args.seed is None else args.seed
    args.model = args.model or "chat-latest"
    api = Api(get_key(args.key_file), args.api_url, args.model, args.effort)
    if args.list_models:
        try:
            print("\n".join(sorted(m["id"] for m in api.request("/models")["data"])))
        except Stop as e:
            sys.exit(f"ai_play.py: {e}")
        return

    if state:
        api.tokens_in, api.tokens_cached, api.tokens_out = state["tokens"]
    else:
        stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        folder = HERE / "playtests" / f"{stamp}-seed{args.seed}"
        folder.mkdir(parents=True)
    with tempfile.TemporaryDirectory() as save_dir:
        test = Playtest(api, args, folder, save_dir, state)
        review = not args.no_review
        try:
            test.play()
        except Stop as e:
            reason = str(e)
            if "API" in reason:
                review = False
        except KeyboardInterrupt:
            reason, review = "interrupted", False
        finally:
            test.game.close()
        test.show(f"\n\n[Session over: {reason}]\n")
        if "can't resume" in reason:
            review = False
        if review and test.turn:
            print("[Writing the review...]")
            try:
                test.review(reason)
            except (Stop, KeyboardInterrupt) as e:
                print(f"[No review: {e or 'interrupted'}]")
        test.write_state()      # (for the token counts)
    print(f"[{test.turn} turns in all; tokens: {api.tokens_in} in "
          f"({api.tokens_cached} of them cached), {api.tokens_out} out]")
    print(f"[Results are in {folder}]")


if __name__ == "__main__":
    main()
