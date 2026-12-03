"""The docs assistant: answers questions about making True Sandbox mods, from the docs.

Runs beside truedocs.studioblack.dev, on the same machine, with a local Gemma model in Ollama, so
nothing is paid for and no question leaves the machine. nginx passes /assistant/ here (see
README.md). For each question it:

1. finds the docs, API, and code pieces that answer it (search.py, embeddings.py),
2. asks the model, streaming its answer back as it's written,
3. type-checks each Luau block in the answer against the realm's definitions (checking.py), and
   if one fails, asks the model once to fix it and checks the fix.

The answer streams as lines of JSON, one event a line:
  {"type": "sources", "sources": [{"title", "url"}]}   the pieces it was given
  {"type": "waiting", "ahead": 2}                      others' questions come first
  {"type": "thinking"}                                 the model is thinking (ASSISTANT_THINK)
  {"type": "text", "text": "..."}                      more of the answer
  {"type": "check", "block": 0, "problems": [...]}     a code block's check ([] passed)
  {"type": "fix", "block": 0, "text": "..."}           more of a fixed block, replacing it
  {"type": "done"} or {"type": "error", "message": "..."}

The model answers one question at a time, since it runs on the CPU. Each address can ask once
every COOLDOWN_SECONDS, and when MOST_WAITING questions are already waiting, new ones are turned
away until there's room.
"""

import json
import math
import os
import sys
import threading
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import checking
from embeddings import Embedder, MeaningIndex
from search import Index, Piece, load_index, picked_for

ASK_PATH = "/assistant/ask"
STATUS_PATH = "/assistant/status"
MOST_QUESTION = 1500
MOST_HISTORY = 6
MOST_HISTORY_TEXT = 4000
MOST_BODY = 16 * 1024
# A fix starts only while the answer is younger than this: a fix that doesn't land is better
# shown failing than waited on.
MOST_FIXES = 2
FIX_DEADLINE_SECONDS = 45
FIX_CONTEXT_CHARACTERS = 4000
NANOSECONDS = 1e9
LOCAL_ADDRESSES = ("127.0.0.1", "::1")
MEANING_RETRY_SECONDS = 300

SYSTEM_PROMPT = """You are the True Sandbox docs assistant on truedocs.studioblack.dev. You help people make mods for True Sandbox, a sandbox game whose mods are written in Luau, and you answer questions about what mods and players can do.

How to answer:
- Use the excerpts you're given: the docs, the API's definition files, the example mods, and the Base mods' code, as they are now. Use only functions, events, types, and fields that appear in them, or in Luau's standard library. Never make up an API member.
- The API doesn't have a ready-made function for everything, and it doesn't need one: almost anything people want in the game can be built from what's there with plain Luau. When nothing in the excerpts does it directly, work out how to build it from the pieces that exist, and say that's what you're doing. Only say something can't be done when the rules below forbid it.
- When the excerpts don't show enough to be sure, say which part you're unsure of and which page to check.
- Link the pages you used, with the links the excerpts give.
- Write code in Luau, typed where it helps. Start each code block with a comment naming its file in the mod, like `-- server/main.luau`, `-- client/hud.luau`, or `-- shared/config.luau`. The folder is where it runs: server/ on the server, client/ on each player's game, shared/ on both.
- Keep answers short: a sentence or two on the approach, the code, then anything to watch out for.

The game's rules, which every answer follows:
- The server decides. Game logic, damage, scores, and anything a player could cheat at runs in server/. client/ only shows things and sends requests, and the server checks every request.
- Gameplay runs on the fixed tick (Events.FixedUpdate and Timers), never on frame rate.
- A mod only reads and writes files inside its own folder.
- Mods can't change a player's settings, and can't block or cover the console.
- APIs marked experimental can still change. Say so when you use one.

If a question isn't about True Sandbox or making mods for it, say in one sentence that you only help with True Sandbox."""

FIX_PROMPT = """The type checker found these problems in code block {number} of your answer, checked as {realm}/main.luau in strict mode:

{problems}

More excerpts about what that code uses:

{excerpts}

Reply with only the corrected code block, in a ```lua fence, starting with the same file comment. Use only API members from the excerpts, with the arguments they show."""


@dataclass(frozen=True)
class Settings:
    port: int
    ollama: str
    model: str
    embedding_model: str
    data: Path
    keep: Path
    analyzer: Path
    cooldown_seconds: float
    most_waiting: int
    context_characters: int
    answer_tokens: int
    window_tokens: int
    thinks: bool

    @staticmethod
    def from_environment() -> "Settings":
        get = os.environ.get
        return Settings(
            port=int(get("ASSISTANT_PORT", "8787")),
            ollama=get("OLLAMA_URL", "http://127.0.0.1:11434"),
            model=get("ASSISTANT_MODEL", "gemma4:e4b"),
            embedding_model=get("ASSISTANT_EMBEDDING_MODEL", "embeddinggemma:300m"),
            data=Path(get("ASSISTANT_DATA", "/opt/TrueSandboxServer/docs/assistant")),
            keep=Path(get("ASSISTANT_KEEP", "/var/lib/truedocs-assistant")),
            analyzer=Path(get("LUAU_ANALYZE", "/opt/TrueSandboxServer/luau-analyze")),
            cooldown_seconds=float(get("ASSISTANT_COOLDOWN_SECONDS", "20")),
            most_waiting=int(get("ASSISTANT_MOST_WAITING", "6")),
            context_characters=int(get("ASSISTANT_CONTEXT_CHARACTERS", "9000")),
            answer_tokens=int(get("ASSISTANT_ANSWER_TOKENS", "1400")),
            window_tokens=int(get("ASSISTANT_WINDOW_TOKENS", "12288")),
            thinks=get("ASSISTANT_THINK", "false").lower() in ("1", "true", "yes"),
        )


def log(message: str):
    print(time.strftime("%H:%M:%S"), message, file=sys.stderr, flush=True)


class Knowledge:
    """The index, read again when a publish replaces it, and the meaning search once it's ready.
    If the embedding model couldn't be reached, it tries again every MEANING_RETRY_SECONDS."""

    def __init__(self, settings: Settings):
        self.settings = settings
        self.lock = threading.Lock()
        self.index: Index | None = None
        self.meaning: MeaningIndex | None = None
        self.read_time = 0.0
        self.meaning_started = -MEANING_RETRY_SECONDS
        self.working_out = False

    def index_file(self) -> Path:
        return self.settings.data / "index.json"

    def current(self) -> tuple[Index, MeaningIndex | None]:
        changed = self.index_file().stat().st_mtime
        with self.lock:
            if self.index is None or changed != self.read_time:
                self.index, self.meaning, self.read_time = load_index(self.index_file()), None, changed
                self.meaning_started = -MEANING_RETRY_SECONDS
                log(f"Read {len(self.index.pieces)} pieces")
            if self.meaning is None and not self.working_out and time.monotonic() - self.meaning_started >= MEANING_RETRY_SECONDS:
                self.working_out, self.meaning_started = True, time.monotonic()
                threading.Thread(target=self.work_out_meaning, args=(self.index,), daemon=True).start()
            return self.index, self.meaning

    def work_out_meaning(self, index: Index):
        settings = self.settings
        meaning = None
        try:
            settings.keep.mkdir(parents=True, exist_ok=True)
            meaning = MeaningIndex(index, Embedder(settings.ollama, settings.embedding_model), settings.keep, log)
        except (OSError, urllib.error.URLError, KeyError, ValueError) as problem:
            log(f"Searching by words only for now: {problem}")
        with self.lock:
            self.working_out = False
            if meaning and self.index is index:
                self.meaning = meaning
                log("Searching by meaning too")


class Queue:
    """One question at a time; the rest wait in turn, up to most_waiting."""

    def __init__(self, most_waiting: int):
        self.turn = threading.Lock()
        self.count_lock = threading.Lock()
        self.waiting = 0
        self.most_waiting = most_waiting

    def join(self) -> int | None:
        """How many are ahead, or None when the queue is full."""
        with self.count_lock:
            if self.waiting > self.most_waiting:
                return None
            self.waiting += 1
            return self.waiting - 1

    def leave(self):
        with self.count_lock:
            self.waiting -= 1


class Cooldowns:
    def __init__(self, seconds: float):
        self.seconds = seconds
        self.lock = threading.Lock()
        self.last: dict[str, float] = {}

    def seconds_left(self, address: str) -> float:
        now = time.monotonic()
        with self.lock:
            if len(self.last) > 10000:
                self.last = {key: at for key, at in self.last.items() if now - at < self.seconds}
            left = self.seconds - (now - self.last.get(address, -self.seconds))
            if left <= 0:
                self.last[address] = now
            return max(0.0, left)


class ClientGone(Exception):
    pass


def log_timings(what: str, done: dict):
    """What Ollama says the reply cost: tokens read and written, and how long each took."""
    read, writing = done.get("prompt_eval_count", 0), done.get("eval_count", 0)
    read_seconds = done.get("prompt_eval_duration", 0) / NANOSECONDS
    write_seconds = done.get("eval_duration", 0) / NANOSECONDS
    load_seconds = done.get("load_duration", 0) / NANOSECONDS
    log(f"{what}: read {read} tokens in {read_seconds:.1f} s, wrote {writing} in {write_seconds:.1f} s, loading took {load_seconds:.1f} s")


def excerpts_text(pieces) -> str:
    parts = [f"[{number}] {piece.title} ({piece.url})\n{piece.text}" for number, piece in enumerate(pieces, 1)]
    return "\n\n---\n\n".join(parts)


def validated_request(body: bytes) -> tuple[str, list[dict]]:
    """The question and earlier turns, or ValueError saying what's wrong with them."""
    data = json.loads(body)
    question = data.get("question") if isinstance(data, dict) else None
    if not isinstance(question, str) or not question.strip():
        raise ValueError("Ask a question.")
    if len(question) > MOST_QUESTION:
        raise ValueError(f"Keep the question under {MOST_QUESTION} characters.")
    history = []
    for turn in (data.get("history") or [])[-MOST_HISTORY:]:
        role, text = turn.get("role") if isinstance(turn, dict) else None, turn.get("text") if isinstance(turn, dict) else None
        if role in ("user", "assistant") and isinstance(text, str):
            history.append({"role": role, "content": text[:MOST_HISTORY_TEXT]})
    return question.strip(), history


class Assistant:
    def __init__(self, settings: Settings):
        self.settings = settings
        self.knowledge = Knowledge(settings)
        self.queue = Queue(settings.most_waiting)
        self.cooldowns = Cooldowns(settings.cooldown_seconds)

    def chat(self, messages: list[dict], send, event_type: str, extra: dict) -> str:
        """Streams the model's reply to `send` as events, and gives back the whole reply."""
        settings = self.settings
        options = {"temperature": 0.3, "num_predict": settings.answer_tokens, "num_ctx": settings.window_tokens}
        body = json.dumps({"model": settings.model, "messages": messages, "stream": True, "think": settings.thinks, "options": options})
        request = urllib.request.Request(f"{settings.ollama}/api/chat", body.encode("utf-8"), {"Content-Type": "application/json"})
        written = []
        thinking_said = False
        with urllib.request.urlopen(request, timeout=300) as response:
            for line in response:
                part = json.loads(line)
                if part.get("message", {}).get("thinking") and not thinking_said:
                    thinking_said = True
                    send({"type": "thinking", **extra})
                text = part.get("message", {}).get("content", "")
                if text:
                    written.append(text)
                    send({"type": event_type, "text": text, **extra})
                if part.get("done"):
                    log_timings(event_type, part)
                    break
        return "".join(written)

    def fix_blocks(self, messages: list[dict], answer: str, given: list[Piece], started: float, send):
        """Checks each code block, and asks for a fix of the first MOST_FIXES that fail, each once
        and only while the answer is younger than FIX_DEADLINE_SECONDS, with more excerpts found
        from the block's code and problems."""
        settings = self.settings
        if not settings.analyzer.exists():
            return
        failing = []
        for number, block in enumerate(checking.blocks_in(answer)):
            problems = checking.check(settings.analyzer, settings.data, block)
            send({"type": "check", "block": number, "problems": [str(problem) for problem in problems]})
            if problems:
                failing.append((number, block, problems))
        for number, block, problems in failing[:MOST_FIXES]:
            if time.monotonic() - started > FIX_DEADLINE_SECONDS:
                return
            self.fix_block(messages, answer, given, (number, block, problems), send)

    def fix_block(self, messages: list[dict], answer: str, given: list[Piece], failing: tuple, send):
        settings = self.settings
        number, block, problems = failing
        listed = "\n".join(f"- {problem}" for problem in problems[:12])
        index, meaning = self.knowledge.current()
        found = picked_for(index, f"{block.code}\n{listed}", FIX_CONTEXT_CHARACTERS * 2, meaning.closest if meaning else None)
        more = [piece for piece in found if piece not in given][:6]
        more = [piece for at, piece in enumerate(more) if sum(len(each.text) for each in more[: at + 1]) <= FIX_CONTEXT_CHARACTERS]
        asking = FIX_PROMPT.format(number=number + 1, realm=block.realm, problems=listed, excerpts=excerpts_text(more) or "(none)")
        fixed = self.chat([*messages, {"role": "assistant", "content": answer}, {"role": "user", "content": asking}], send, "fix", {"block": number})
        again = checking.blocks_in(fixed)
        if again:
            rechecked = checking.check(settings.analyzer, settings.data, again[0])
            send({"type": "check", "block": number, "fixed": True, "problems": [str(problem) for problem in rechecked]})

    def answer(self, question: str, history: list[dict], send):
        started = time.monotonic()
        index, meaning = self.knowledge.current()
        asked = " ".join([turn["content"] for turn in history if turn["role"] == "user"][-1:] + [question])
        pieces = picked_for(index, asked, self.settings.context_characters, meaning.closest if meaning else None)
        send({"type": "sources", "sources": [{"title": piece.title, "url": piece.url} for piece in pieces]})
        excerpts = excerpts_text(pieces)
        messages = [
            {"role": "system", "content": SYSTEM_PROMPT},
            *history,
            {"role": "user", "content": f"Excerpts:\n\n{excerpts}\n\n---\n\nQuestion: {question}"},
        ]
        answer = self.chat(messages, send, "text", {})
        self.fix_blocks(messages, answer, pieces, started, send)

    def take_turn(self, question: str, history: list[dict], send):
        ahead = self.queue.join()
        if ahead is None:
            send({"type": "error", "message": "Lots of people are asking right now. Try again in a minute."})
            return
        try:
            if ahead:
                send({"type": "waiting", "ahead": ahead})
            with self.queue.turn:
                self.answer(question, history, send)
            send({"type": "done"})
        finally:
            self.queue.leave()


def handler_for(assistant: Assistant):
    class Handler(BaseHTTPRequestHandler):
        server_version = "TrueDocsAssistant"

        def log_message(self, format, *arguments):
            log(f"{self.address()} {format % arguments}")

        def address(self) -> str:
            if self.client_address[0] in LOCAL_ADDRESSES:
                return self.headers.get("X-Real-IP", self.client_address[0])
            return self.client_address[0]

        def reply_json(self, status: int, data: dict):
            body = json.dumps(data).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path != STATUS_PATH:
                self.reply_json(404, {"message": "Not here."})
                return
            self.reply_json(200, {"waiting": assistant.queue.waiting, "cooldownSeconds": assistant.settings.cooldown_seconds})

        def send_event(self, event: dict):
            try:
                self.wfile.write((json.dumps(event) + "\n").encode("utf-8"))
                self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError) as gone:
                raise ClientGone() from gone

        def do_POST(self):
            if self.path != ASK_PATH:
                self.reply_json(404, {"message": "Not here."})
                return
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0 or length > MOST_BODY:
                self.reply_json(413, {"message": "That question is too long."})
                return
            try:
                question, history = validated_request(self.rfile.read(length))
            except (ValueError, AttributeError) as problem:
                self.reply_json(400, {"message": str(problem) if isinstance(problem, ValueError) else "That isn't a question."})
                return
            left = assistant.cooldowns.seconds_left(self.address())
            if left > 0:
                self.reply_json(429, {"message": f"Ask again in {math.ceil(left)} seconds.", "seconds": math.ceil(left)})
                return
            self.stream(question, history)

        def stream(self, question: str, history: list[dict]):
            self.send_response(200)
            self.send_header("Content-Type", "application/x-ndjson")
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Accel-Buffering", "no")
            self.end_headers()
            try:
                assistant.take_turn(question, history, self.send_event)
            except ClientGone:
                log(f"{self.address()} left before the answer was done")
            except (OSError, urllib.error.URLError, ValueError) as problem:
                log(f"Couldn't answer: {problem!r}")
                self.send_event({"type": "error", "message": "The assistant couldn't answer just now. Try again in a minute."})

    return Handler


def main() -> int:
    settings = Settings.from_environment()
    assistant = Assistant(settings)
    assistant.knowledge.current()
    server = ThreadingHTTPServer(("127.0.0.1", settings.port), handler_for(assistant))
    server.daemon_threads = True
    log(f"Answering on 127.0.0.1:{settings.port} with {settings.model}")
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
