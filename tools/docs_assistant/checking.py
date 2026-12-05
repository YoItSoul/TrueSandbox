"""Type-checks the Luau the assistant writes, the way check_api.sh checks the docs' own code.

Each code block names its file on its first line (`-- server/main.luau`), and that folder is the
realm it runs in. All of an answer's blocks are written out together as one mod, so a client file
that requires `../shared/notes` gets the shared file's types, and each realm's files are checked
in strict mode against that realm's definitions, which the site's build writes beside the index.
An error is put down to the file it's in, so a mistake in a shared file shows once, on that file.

A check can't prove code works, and it misses some mistakes (a wrong key in an options table
written inline passes, which options.py checks instead), but it does catch members that don't
exist, wrong arguments, and code in the wrong realm. When the analyzer can't run at all, such as
when it can't read the definitions, that's CheckerFailed, never a pass.
"""

import posixpath
import re
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

CODE_BLOCK = re.compile(r"```(?:lua|luau)[^\n]*\n(?P<code>.*?)```", re.DOTALL)
# The docs write a file's first line as its path, sometimes with what it's for after it:
# `-- shared/modes.luau: run on both sides, so players' games predict the mode.`
FILE_LINE = re.compile(r"^\s*--\s*(?P<path>(?P<realm>server|client|shared)/[\w/]+\.luau)(?:\s*$|[:\s(]\s*\S)")
ANALYZER_LINE = re.compile(r"^(?P<file>.+?)\((?P<line>\d+),(?P<column>\d+)\): (?P<kind>\w+): (?P<message>.*)$")
# Only errors count (TypeError, SyntaxError): lint warnings like LocalUnused don't stop code
# working, and fixing one costs a whole round with the model. A require of a file the answer
# doesn't include is an error: whatever it gives back has no type, so nothing done with it could
# be checked.
UNRESOLVED = ("Unknown require", "Cannot require", "unresolved require")
UNRESOLVED_SAID = "This requires a file the answer doesn't include, so nothing it gives can be checked. Include that file as its own code block, with its path as the block's first line, or don't require it."
# A file that's there but returns nothing can't be required either, and the analyzer says so in
# a message that also starts "Cannot require": said apart, or the rewrite looks for a missing file.
NO_RETURN = "does not return exactly 1 value"
NO_RETURN_SAID = "The file this requires doesn't return a value, so it can't be required. End that file with `return` and what other files use from it, like `return table.freeze({ Moon = Moon })`, or don't require it."
REQUIRED = re.compile(r"""require\(\s*["']([^"']+)["']""")
# A file's path written just above its block, like "`server/main.luau`:", counts as its first line.
PATH_ABOVE = re.compile(r"(?P<path>(?P<realm>server|client|shared)/[\w/]+\.luau)\W*$")
# Code copied from a docs page can use a value the page took as made (`guard`, `player`), which
# no file of the answer makes. Said plainly, so the rewrite makes it.
UNKNOWN_GLOBAL = re.compile(r"^Unknown global '([a-z_]\w*)'")
UNKNOWN_GLOBAL_SAID = "`{name}` is used here, but nothing in this file makes it. Make it first, like `local guard = Characters.spawn(...)`, or get it from the API, like a player from `Events.PlayerJoined` or `Players.all()`."
FRAME_EVENT = re.compile(r"\bEvents\.Update\b")
FRAME_EVENT_SAID = "`Events.Update` comes every frame, for what players see and hear. Game logic on the server goes in `Events.FixedUpdate`, on the game's fixed tick, or in `Timers.every`."
TYPED_ONLY = re.compile(r"^\s*local\s+([A-Za-z_]\w*)\s*:[^=]*$")
UNMADE_SAID = "`{name}` is given a type but never a value, so it's nil when the code runs. Make it, like `local guard = Characters.spawn(...)`, or get it from the API."
# A value that may be nil, used as if it can't be: "Value of type 'Connection?' could be nil", and
# its twin when it's passed on, "Expected this to be 'Connection', but got 'Connection?'". The
# analyzer's words don't say what to do, and a small model rewrites the same line again.
MAYBE_NIL = re.compile(r"^Value of type '(?P<type>[^'\n]+)\?' could be nil")
MAYBE_NIL_PASSED = re.compile(r"^Expected this to be '(?P<type>[^'\n]+)', but got '(?P=type)\?'")
MAYBE_NIL_SAID = "This value's type is `{type}?`, so it may be nil here and can't be used as it is. Check it first, like `if following then following:disconnect() end`, or declare it as `local following: {type}` (no `?`) and give it its value before anything uses it, as in `following = Timers.every(...)`."
MODE_LINE = re.compile(r"^\s*--!\w+\s*$")
CHECK_SECONDS = 20
# A type spelled out in full can run to thousands of characters; its start says enough.
LONG_TYPE = re.compile(r"'([^'\n]{120,})'")


def shortened(message: str) -> str:
    return LONG_TYPE.sub(lambda long: f"'{long[1][:100]}…'", message)


class CheckerFailed(Exception):
    """The analyzer couldn't check the code, so nothing it said can be trusted."""


@dataclass(frozen=True)
class Block:
    code: str
    realm: str
    path: str


@dataclass(frozen=True)
class Problem:
    file: str
    line: int
    message: str

    def __str__(self) -> str:
        return f"line {self.line}: {self.message}"


def blocks_in(answer: str) -> list[Block]:
    """Each Luau block, at the path its first line names (or the line just above it), or
    server/block_N.luau without one. A path named twice keeps the later block under a path of its
    own."""
    blocks: list[Block] = []
    for number, match in enumerate(CODE_BLOCK.finditer(answer), 1):
        code = match["code"]
        above = answer[: match.start()].rstrip().rsplit("\n", 1)[-1]
        named = FILE_LINE.match(first_line(code)) or PATH_ABOVE.search(above)
        realm, path = (named["realm"], named["path"]) if named else ("server", f"server/block_{number}.luau")
        if any(block.path == path for block in blocks):
            path = path.replace(".luau", f"_{number}.luau")
        blocks.append(Block(code, realm, path))
    return blocks


def first_line(code: str) -> str:
    """The line that names the file: the first with something on it, past a `--!strict` (or
    another mode line) written above the path."""
    for line in code.split("\n"):
        if line.strip() and not MODE_LINE.match(line):
            return line
    return ""


def problems_in(output: str) -> list[Problem]:
    """The errors in the analyzer's output. A message can go on over the next lines (a type
    mismatch says what didn't match under it), and those lines are joined to it."""
    problems: list[Problem] = []
    counts = False
    for line in output.splitlines():
        reported = ANALYZER_LINE.match(line)
        if not reported:
            if counts and line.strip():
                last = problems[-1]
                problems[-1] = Problem(last.file, last.line, f"{last.message} {shortened(line.strip())}")
            continue
        counts = reported["kind"].endswith("Error")
        if counts:
            problems.append(Problem(reported["file"], int(reported["line"]), said_plainly(reported["message"])))
    return problems


def frame_problems(block: Block) -> list[Problem]:
    """Game logic on a frame event: on the server, `Events.Update` comes as often as the server
    draws frames, while gameplay runs on the fixed tick (FixedUpdate) or timers. No server code
    in base or the examples uses it."""
    if block.realm != "server":
        return []
    found = []
    for number, line in enumerate(block.code.split("\n"), 1):
        if FRAME_EVENT.search(line.split("--", 1)[0]):
            found.append(Problem(block.path, number, FRAME_EVENT_SAID))
    return found


def unmade_locals(block: Block) -> list[Problem]:
    """A local given a type but never a value (`local guard: Character`), which the type check
    takes at its word though it's nil when the code runs. One assigned or defined as a function
    later is fine, and so is a type that goes on over the next lines."""
    lines = [line.split("--", 1)[0] for line in block.code.split("\n")]
    found = []
    for number, line in enumerate(lines, 1):
        declared = TYPED_ONLY.match(line)
        if not declared or sum(line.count(c) for c in "({[") != sum(line.count(c) for c in ")}]"):
            continue
        name = re.escape(declared[1])
        assigned = re.compile(rf"^\s*(?:{name}\s*=(?!=)|function\s+{name}\s*\()")
        if not any(assigned.match(other) for other in lines[number:]):
            found.append(Problem(block.path, number, UNMADE_SAID.format(name=declared[1])))
    return found


def said_plainly(message: str) -> str:
    """The analyzer's message, or what to do about it where its own words don't say."""
    if NO_RETURN in message:
        return NO_RETURN_SAID
    if any(said in message for said in UNRESOLVED):
        return UNRESOLVED_SAID
    unknown = UNKNOWN_GLOBAL.match(message)
    if unknown:
        return UNKNOWN_GLOBAL_SAID.format(name=unknown[1])
    maybe_nil = MAYBE_NIL.match(message) or MAYBE_NIL_PASSED.match(message)
    if maybe_nil:
        return MAYBE_NIL_SAID.format(type=maybe_nil["type"])
    return shortened(message)


def run_realm(analyzer: Path, definitions: Path, folder: Path, files: list[str], realm: str) -> str:
    command = [str(analyzer), "--mode=strict", f"--definitions={(definitions / f'{realm}.d.luau').resolve()}", *files]
    try:
        result = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=CHECK_SECONDS)
    except subprocess.TimeoutExpired:
        return f"{files[0]}(1,1): TypeError: The type check took too long."
    said = result.stdout + result.stderr
    failed = [line for line in said.splitlines() if line.startswith("Error:")]
    if failed:
        raise CheckerFailed(failed[0])
    return said


def check_answer(analyzer: Path, definitions: Path, blocks: list[Block]) -> list[list[Problem]]:
    """What's wrong with each block, in order ([] where it passes), with the answer's blocks
    checked together as one mod. A shared file required from both sides is checked with each,
    and its errors are kept once."""
    with tempfile.TemporaryDirectory() as temporary:
        folder = Path(temporary)
        for block in blocks:
            file = folder / "mod" / block.path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(block.code, encoding="utf-8")
        found: dict[Path, list[Problem]] = {}
        for realm in sorted({block.realm for block in blocks}):
            files = [f"mod/{block.path}" for block in blocks if block.realm == realm]
            for problem in problems_in(run_realm(analyzer, definitions, folder, files, realm)):
                kept = found.setdefault((folder / problem.file).resolve(), [])
                if all((each.line, each.message) != (problem.line, problem.message) for each in kept):
                    kept.append(problem)
        paths = [block.path for block in blocks]
        return [[naming_the_file(problem, block, paths) for problem in found.get((folder / "mod" / block.path).resolve(), [])] for block in blocks]


def naming_the_file(problem: Problem, block: Block, paths: list[str]) -> Problem:
    """An unresolved require's problem, saying which file it asked for, read from its line. When
    the answer has a file of that name, the require's path is what's wrong: paths go from the
    file they're in, so from server/ the answer's shared/modes.luau is "../shared/modes"."""
    lines = block.code.split("\n")
    asked = REQUIRED.search(lines[problem.line - 1]) if problem.message == UNRESOLVED_SAID and problem.line <= len(lines) else None
    if not asked:
        return problem
    meant = [path for path in paths if path != block.path and posixpath.basename(path) == posixpath.basename(asked[1]) + ".luau"]
    if meant:
        relative = posixpath.relpath(meant[0].removesuffix(".luau"), posixpath.dirname(block.path))
        relative = relative if relative.startswith(".") else f"./{relative}"
        said = f'This requires "{asked[1]}", but a require\'s path goes from the file it\'s in, so from {block.path} the answer\'s {meant[0]} is "{relative}".'
        return Problem(problem.file, problem.line, said)
    said = f'This requires "{asked[1]}", a file the answer doesn\'t include, so nothing it gives can be checked. Include that file as its own code block, with its path as the block\'s first line, or don\'t require it.'
    return Problem(problem.file, problem.line, said)
