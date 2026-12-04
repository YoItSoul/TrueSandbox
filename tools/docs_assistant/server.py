"""The docs assistant: answers questions about making True Sandbox mods, from the docs.

Runs beside truedocs.studioblack.dev, on the same machine, with a local Gemma model in Ollama, so
nothing is paid for and no question leaves the machine. nginx passes /assistant/ here (see
README.md). An answer must never say something false about the API, so nothing the model writes
is shown until it's checked. For each question it:

1. finds the docs, API, and code pieces that answer it (search.py, embeddings.py),
2. asks the model, with those pieces and the exact declarations of the API names in them
   (reference.py), and keeps the answer back,
3. checks every API name the answer mentions (verify.py) and type-checks its Luau blocks together,
   as one mod, against each realm's definitions (checking.py),
4. if anything failed, gives the model what failed, the closest real names, the pages about them,
   and their declarations, and checks its new answer the same way, up to MOST_REWRITES times
   while the answer is younger than REWRITE_DEADLINE_SECONDS, and
5. shows the answer only if it passed. If only its code still fails, it shows the words, which
   passed the name check, without any code. If the words fail too, it shows none, and says which
   pages cover the question instead.

The checks can't prove an answer right: they prove every name in it exists and every code block
type-checks. What it says those names do comes from the pages it was given.

Each question is a job (jobs.py) that goes on if the visitor's page changes: POST /assistant/ask
asks, and GET /assistant/result/<id>?from=<n> picks its events up again, without counting as a
new question. The visitor's page hears lines of JSON, one event a line:
  {"type": "job", "id": "..."}                                  the job, to pick up again
  {"type": "sources", "sources": [{"title", "section", "url", "snippet"}]}
                                                               the pieces it was given, at once
  {"type": "alive"}                                             still working, sent while idle
  {"type": "waiting", "ahead": 2}                               others' questions come first
  {"type": "progress", "stage": "writing", "words": 120}        how far along it is: reading,
                                                               writing, checking, or fixing
  {"type": "answer", "text": "...", "blocks": 1}                the checked answer
  {"type": "answer", "text": "...", "blocks": 0, "codeWithheld": true, "problems": [...]}
                                                               its checked words, without code
  {"type": "withheld", "problems": [...]}                       no answer passed the checks
  {"type": "done"} or {"type": "error", "message": "..."}

The model answers one question at a time, since it runs on the CPU. Each address can ask once
every COOLDOWN_SECONDS, and when MOST_WAITING questions are already waiting, new ones are turned
away until there's room.
"""

import json
import math
import os
import re
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import checking
import jobs
import options
import reference
import verify
from embeddings import Embedder, MeaningIndex
from search import Index, Piece, load_index, picked_for

ASK_PATH = "/assistant/ask"
STATUS_PATH = "/assistant/status"
RESULT_PATH = re.compile(r"/assistant/result/(?P<id>[A-Za-z0-9_-]{16,64})(?:\?from=(?P<start>\d{1,4}))?")
HEARTBEAT_SECONDS = 15
SNIPPET_CHARACTERS = 180
SEARCH_PATH = "/assistant/search?"
# What a code file's link says it is, like "crate_spawner example" over "server/crate_spawner.luau".
CODE_KINDS = {"example": "{mod} example", "base": "Base's {mod} mod"}
MOST_SEARCH = 200
SEARCH_RESULTS = 6
# Stands where code was taken out of an answer shown without its code; the page draws it as a note.
CODE_HELD_BACK = "[code held back]"
MOST_QUESTION = 1500
MOST_HISTORY = 6
MOST_HISTORY_TEXT = 4000
MOST_BODY = 16 * 1024
REVISE_CONTEXT_CHARACTERS = 5000
# Up to two rewrites, each started only while the answer is younger than this: past it, a
# visitor would wait over a minute for what may still be withheld.
MOST_REWRITES = 2
REWRITE_DEADLINE_SECONDS = 50
PROGRESS_EVERY = 20
NANOSECONDS = 1e9
LOCAL_ADDRESSES = ("127.0.0.1", "::1")
MEANING_RETRY_SECONDS = 300

SYSTEM_PROMPT = """You are the True Sandbox docs assistant on truedocs.studioblack.dev. You help people make mods for True Sandbox, a sandbox game whose mods are written in Luau, and you answer questions about what mods and players can do.

How to answer:
- Never say anything false about the API. Use only the API names in the excerpts and the declarations given with them, and Luau's own libraries as far as the excerpts show them. Call each function with exactly the arguments its declaration lists, and pass only the fields its options type has. Say what a function does only as the excerpts say. Never guess a name, an argument, a default, or a limit.
- Every answer is checked before anyone sees it: each API name has to exist, and each code block has to pass Luau's type checker against the real API. An answer that fails isn't shown.
- The API doesn't have a ready-made function for everything, and it doesn't need one: almost anything people want in the game can be built from what's there with plain Luau. When nothing in the excerpts does it directly, work out how to build it from the pieces that exist, and say that's what you're doing. Only say something can't be done when the rules below forbid it.
- When the excerpts don't show enough to be sure, leave that part out and say which page covers it, rather than guess.
- Link the pages you used, with the links the excerpts give.
- Write code in Luau, typed where it helps. Start each code block with a comment naming its file in the mod, like `-- server/main.luau`, `-- client/hud.luau`, or `-- shared/config.luau`. The folder is where it runs: server/ on the server, client/ on each player's game, shared/ on both. A type or table more than one file uses goes in a shared/ file with `export type`, and each file that uses it requires it, like `local Notes = require("../shared/notes")`. A require's path goes from the file it's in, so from server/ or client/ a shared file is `"../shared/name"`, and a file that's required ends with `return` and what the others use from it. The answer's files are checked together, as one mod, so every file the code requires has to be in the answer. The API's globals (listed below) and Luau's libraries are there in every file without a require: never require them, and never name a local, a parameter, or a loop variable after one. Game logic runs on the game's fixed tick: on the server use `Events.FixedUpdate` or `Timers.every`, never `Events.Update`, which comes every frame and is for what players see and hear. An excerpt's code can start with a line like `-- Assumes these, made by your own code: guard: Character`: those aren't globals, so code that uses them has to make or find them first, like `Characters.spawn(...)`, `Players.all()`, or a player from `Events.PlayerJoined`. The answer's code makes or finds everything it uses: never leave a value to be made elsewhere, as `local guard: Character` with no value is nil when it runs.
- Write every API name in backticks, like `Net.broadcast`.
- Keep answers short: a sentence or two on the approach, the code, then anything to watch out for. Speak to the reader about their mod, never about the excerpts, the declarations, or the checker.
- Write the shortest code that does it, in as few files as you can, usually one. Call the API directly: no wrapper modules, no types of your own, and no type annotations except on function parameters. Luau casts with `::`, never `as`.

An answer looks like this:

To spawn a crate every 10 seconds, run a repeating timer on the server, since the server decides what exists. `Timers.every` calls your function on game time, and `Entities.spawn` makes the crate.

```lua
-- server/crates.luau
Timers.every(10, function()
    Entities.spawn("crates:crate_small", vector.create(0, 5, 0))
end)
```

`Timers.every` gives back a connection: call `disconnect()` on it to stop. See [Timers.every](/api/timers/every/) and [Entities.spawn](/api/entities/spawn/).

The game's rules, which every answer follows:
- The server decides. Game logic, damage, scores, and anything a player could cheat at runs in server/. client/ only shows things and sends requests, and the server checks every request.
- Gameplay runs on the fixed tick (Events.FixedUpdate and Timers), never on frame rate.
- A mod only reads and writes files inside its own folder.
- Mods can't change a player's settings, and can't block or cover the console.
- APIs marked experimental can still change. Say so when you use one.

If a question isn't about True Sandbox or making mods for it, say in one sentence that you only help with True Sandbox."""

REVISE_PROMPT = """Your answer can't be shown yet. The checker found these problems:

{problems}

Excerpts about what you need instead:

{excerpts}

The exact declarations of the API names involved:

{declarations}

Write the whole answer again with every problem fixed, in the same form. Use only API names from the excerpts and these declarations, with exactly the arguments the declarations list. If the excerpts don't show a way to do part of it, leave that part out and say which page covers it. Write it as a fresh answer to the question: don't mention the checker, the problems, the declarations, or that it was written before."""


@dataclass(frozen=True)
class Review:
    problems: list[str]
    unknowns: list[verify.Unknown]
    failing: list[checking.Block]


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
        self.known_names: verify.Known | None = None
        self.declared: reference.Reference | None = None
        self.globals_text = ""

    def index_file(self) -> Path:
        return self.settings.data / "index.json"

    def current(self) -> tuple[Index, MeaningIndex | None]:
        changed = self.index_file().stat().st_mtime
        with self.lock:
            if self.index is None or changed != self.read_time:
                self.index, self.meaning, self.read_time = load_index(self.index_file()), None, changed
                self.known_names = verify.load_known(self.settings.data / "api_known.json")
                self.declared = reference.load_reference(self.settings.data)
                self.globals_text = reference.globals_line((self.settings.data / "api_names.txt").read_text(encoding="utf-8"))
                self.meaning_started = -MEANING_RETRY_SECONDS
                log(f"Read {len(self.index.pieces)} pieces")
            if self.meaning is None and not self.working_out and time.monotonic() - self.meaning_started >= MEANING_RETRY_SECONDS:
                self.working_out, self.meaning_started = True, time.monotonic()
                threading.Thread(target=self.work_out_meaning, args=(self.index,), daemon=True).start()
            return self.index, self.meaning

    def known(self) -> verify.Known:
        self.current()
        assert self.known_names is not None
        return self.known_names

    def declarations(self) -> reference.Reference:
        self.current()
        assert self.declared is not None
        return self.declared

    def globals(self) -> str:
        self.current()
        return self.globals_text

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


def snippet_of(text: str) -> str:
    """The start of a piece's prose, without its code, headings, tables, or Markdown marks, to
    show under its link."""
    prose = re.sub(r"```.*?```", " ", text, flags=re.DOTALL)
    lines = [line for line in prose.splitlines() if line.strip() and not line.lstrip().startswith(("#", "|", "-", "<", "import "))]
    flat = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", " ".join(lines)).replace("`", "").replace("**", "")
    flat = re.sub(r"\s+", " ", flat).strip()
    return flat if len(flat) <= SNIPPET_CHARACTERS else flat[:SNIPPET_CHARACTERS].rsplit(" ", 1)[0] + "…"


def comments_of(code: str) -> str:
    """What a code file says about itself: its comment lines, without the dashes and rules."""
    said = [line.strip().lstrip("-").strip() for line in code.splitlines() if line.strip().startswith("--")]
    flat = " ".join(line for line in said if line and not line.startswith("!") and not set(line) <= set("=-"))
    return flat if len(flat) <= SNIPPET_CHARACTERS else flat[:SNIPPET_CHARACTERS].rsplit(" ", 1)[0] + "…"


def pages_once(pieces: list[Piece]) -> list[Piece]:
    """Each page or file once, at its best piece."""
    seen: set[str] = set()
    kept = []
    for piece in pieces:
        page = piece.url.split("#")[0]
        if page not in seen:
            seen.add(page)
            kept.append(piece)
    return kept


def source_of(piece: Piece) -> dict:
    """A link to show at once: the page, its section, and what it says. A code file's snippet is
    what its comments say, since its code alone reads as noise."""
    page, _, section = piece.title.partition(" › ")
    if piece.kind in CODE_KINDS:
        folder, mod, path = (piece.title.split("/", 2) + ["", ""])[:3]
        page, section = CODE_KINDS[piece.kind].format(mod=mod), path
    snippet = snippet_of(piece.text) if piece.kind == "docs" else comments_of(piece.text)
    return {"title": page, "section": section, "url": piece.url, "snippet": snippet}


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
        self.jobs = jobs.Jobs()

    def chat(self, messages: list[dict], send, stage: str) -> str:
        """The model's whole reply. None of it reaches the visitor before it's checked: they hear
        only how far along it is."""
        settings = self.settings
        options = {"temperature": 0.2, "num_predict": settings.answer_tokens, "num_ctx": settings.window_tokens}
        body = json.dumps({"model": settings.model, "messages": messages, "stream": True, "think": settings.thinks, "options": options})
        request = urllib.request.Request(f"{settings.ollama}/api/chat", body.encode("utf-8"), {"Content-Type": "application/json"})
        written: list[str] = []
        with urllib.request.urlopen(request, timeout=300) as response:
            for line in response:
                part = json.loads(line)
                written.append(part.get("message", {}).get("content", ""))
                if len(written) % PROGRESS_EVERY == 0:
                    send({"type": "progress", "stage": stage, "words": len("".join(written).split())})
                if part.get("done"):
                    log_timings(stage, part)
                    break
        return "".join(written)

    def review(self, answer: str) -> Review:
        """Everything in the answer that isn't in the API or Luau: names, and code that fails the
        type check. Without the type checker, no code can be shown, so code counts as failing."""
        settings = self.settings
        known = self.knowledge.known()
        unknowns = verify.problems_in(known, answer)
        problems = [str(unknown) for unknown in unknowns]
        blocks = checking.blocks_in(answer)
        if blocks and not settings.analyzer.exists():
            return Review([*problems, "The code can't be checked, since the type checker isn't installed."], unknowns, blocks)
        try:
            found = checking.check_answer(settings.analyzer, settings.data, blocks) if blocks else []
        except checking.CheckerFailed as failure:
            log(f"The type checker couldn't run: {failure}")
            return Review([*problems, "The code can't be checked right now."], unknowns, blocks)
        declarations = self.knowledge.declarations()
        found = [[*block_problems, *options.wrong_keys(declarations, block.code), *checking.frame_problems(block), *checking.unmade_locals(block)] for block, block_problems in zip(blocks, found)]
        problems +=[f"{block.path}, {problem}" for block, block_problems in zip(blocks, found) for problem in block_problems]
        failing = [block for block, block_problems in zip(blocks, found) if block_problems]
        return Review(problems, unknowns, failing)

    def excerpts_for(self, review: Review, given: list[Piece]) -> list[Piece]:
        """The pages that say what the answer got wrong: each wrong name's words searched for, so
        "sendToAll" finds the page about sending to everyone, and each failing block's code."""
        index, meaning = self.knowledge.current()
        by_meaning = meaning.closest if meaning else None
        asked = [f"{unknown.name} {' '.join(verify.word_parts(unknown.name))} {' '.join(unknown.closest)}" for unknown in review.unknowns]
        asked += [block.code for block in review.failing]
        more: list[Piece] = []
        for question in asked:
            more += [piece for piece in picked_for(index, question, REVISE_CONTEXT_CHARACTERS, by_meaning)[:3] if piece not in given]
        kept, used = [], 0
        for piece in dict.fromkeys(more):
            if used + len(piece.text) <= REVISE_CONTEXT_CHARACTERS:
                kept.append(piece)
                used += len(piece.text)
        return kept

    def rewrite_request(self, review: Review, given: list[Piece]) -> str:
        """What failed, the pages about it, and the declarations of what the failing code uses and
        of the real names closest to the wrong ones."""
        listed = "\n".join(f"- {problem}" for problem in review.problems[:16])
        closest = tuple(name for unknown in review.unknowns for name in unknown.closest)
        failing_code = "\n".join(block.code for block in review.failing)
        declared = reference.reference_for(self.knowledge.declarations(), failing_code, closest) or "(none)"
        excerpts = excerpts_text(self.excerpts_for(review, given)) or "(none)"
        return REVISE_PROMPT.format(problems=listed, excerpts=excerpts, declarations=declared)

    def answer(self, question: str, history: list[dict], send):
        started = time.monotonic()
        index, meaning = self.knowledge.current()
        asked = " ".join([turn["content"] for turn in history if turn["role"] == "user"][-1:] + [question])
        pieces = picked_for(index, asked, self.settings.context_characters, meaning.closest if meaning else None)
        send({"type": "sources", "sources": [source_of(piece) for piece in pieces]})
        send({"type": "progress", "stage": "reading"})
        excerpts = excerpts_text(pieces)
        declared = reference.reference_for(self.knowledge.declarations(), excerpts) or "(none)"
        system = f"{SYSTEM_PROMPT}\n\nThe API's globals, with the realms each is in: {self.knowledge.globals()}"
        messages = [
            {"role": "system", "content": system},
            *history,
            {"role": "user", "content": f"Excerpts:\n\n{excerpts}\n\n---\n\nThe exact declarations of the API names in the excerpts:\n\n{declared}\n\n---\n\nQuestion: {question}"},
        ]
        draft = self.chat(messages, send, "writing")
        send({"type": "progress", "stage": "checking"})
        review = self.review(draft)
        for _ in range(MOST_REWRITES):
            if not review.problems or time.monotonic() - started > REWRITE_DEADLINE_SECONDS:
                break
            messages = [*messages, {"role": "assistant", "content": draft}, {"role": "user", "content": self.rewrite_request(review, pieces)}]
            draft = self.chat(messages, send, "fixing")
            send({"type": "progress", "stage": "checking"})
            review = self.review(draft)
        if not review.problems:
            send({"type": "answer", "text": draft, "blocks": len(checking.blocks_in(draft))})
            return
        words = self.words_only(draft)
        named = [f"{block.path}: {block.code.split(chr(10), 1)[0][:80]!r}" for block in checking.blocks_in(draft)]
        log(f"{'Kept only the words of' if words else 'Withheld'} an answer: {review.problems} Its blocks, with each first line: {named}")
        if words:
            send({"type": "answer", "text": words, "blocks": 0, "codeWithheld": True, "problems": review.problems})
            return
        send({"type": "withheld", "problems": review.problems})

    def words_only(self, answer: str) -> str | None:
        """The answer without its code, when its code failed but its words pass the name check:
        what it says to do, and the links, are still checked and worth showing. All the code goes,
        not just the blocks that failed, since a block that passed may need one that didn't. What
        comes after the last block goes too: it explains the code that failed (one said
        `Entities.spawn` only takes a position, to excuse its own code), and with that code gone
        it can only mislead."""
        if not checking.blocks_in(answer):
            return None
        *_, last = checking.CODE_BLOCK.finditer(answer)
        kept = answer[: last.end()]
        words = checking.CODE_BLOCK.sub("", kept)
        if verify.problems_in(self.knowledge.known(), words) or not words.strip():
            return None
        return checking.CODE_BLOCK.sub(f"\n\n{CODE_HELD_BACK}\n\n", kept).strip()

    def work_on(self, job: jobs.Job, question: str, history: list[dict]):
        """Answers the question into the job, whoever is following it."""
        try:
            self.take_turn(question, history, job.add)
        except (OSError, urllib.error.URLError, ValueError) as problem:
            log(f"Couldn't answer: {problem!r}")
            job.add({"type": "error", "message": "The assistant couldn't answer just now. Try again in a minute."})
        finally:
            job.finish()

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
            if self.path == STATUS_PATH:
                self.reply_json(200, {"waiting": assistant.queue.waiting, "cooldownSeconds": assistant.settings.cooldown_seconds})
                return
            if self.path.startswith(SEARCH_PATH):
                self.reply_search()
                return
            asked = RESULT_PATH.fullmatch(self.path)
            job = assistant.jobs.get(asked["id"]) if asked else None
            if not job:
                self.reply_json(404, {"message": "That answer is gone. Ask again."})
                return
            self.stream(job, int(asked["start"] or 0))

        def reply_search(self):
            """The best pieces for what's typed in search, by words and meaning, without the
            model: the search window shows them above Pagefind's word matches."""
            typed = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query).get("q", [""])[0].strip()
            if not typed or len(typed) > MOST_SEARCH:
                self.reply_json(400, {"message": f"Search for 1 to {MOST_SEARCH} characters."})
                return
            index, meaning = assistant.knowledge.current()
            pieces = index.best(typed, SEARCH_RESULTS * 3, meaning.closest if meaning else None)
            self.reply_json(200, {"results": [source_of(piece) for piece in pages_once(pieces)[:SEARCH_RESULTS]]})

        def send_event(self, event: dict):
            try:
                self.wfile.write((json.dumps(event) + "\n").encode("utf-8"))
                self.wfile.flush()
            except ConnectionError as gone:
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
            job = assistant.jobs.create()
            job.add({"type": "job", "id": job.id})
            threading.Thread(target=assistant.work_on, args=(job, question, history), daemon=True).start()
            self.stream(job, 0)

        def stream(self, job: jobs.Job, start: int):
            """The job's events from `start` on, as they come, until it's done or the page goes. A
            line every HEARTBEAT_SECONDS keeps the connection from looking idle while it waits."""
            self.send_response(200)
            self.send_header("Content-Type", "application/x-ndjson")
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Accel-Buffering", "no")
            self.end_headers()
            try:
                self.follow(job, start)
            except ClientGone:
                log(f"{self.address()} left; the answer goes on for when they come back")

        def follow(self, job: jobs.Job, start: int):
            sent = start
            while True:
                events, done = job.wait_from(sent, HEARTBEAT_SECONDS)
                for event in events:
                    self.send_event(event)
                sent += len(events)
                if done and not events:
                    return
                if not events:
                    self.send_event({"type": "alive"})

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
