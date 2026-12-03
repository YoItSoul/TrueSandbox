"""Type-checks the Luau the assistant writes, the way check_api.sh checks the docs' own code.

Each code block names its file on its first line (`-- server/main.luau`), and that folder is the
realm it runs in. All of an answer's blocks are written out together as one mod, so a client file
that requires `../shared/notes` gets the shared file's types, and each realm's files are checked
in strict mode against that realm's definitions, which the site's build writes beside the index.
An error is put down to the file it's in, so a mistake in a shared file shows once, on that file.

A check can't prove code works, and it misses some mistakes (a wrong key in an options table can
pass), but it does catch members that don't exist, wrong arguments, and code in the wrong realm.
"""

import re
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

CODE_BLOCK = re.compile(r"```(?:lua|luau)[^\n]*\n(?P<code>.*?)```", re.DOTALL)
FILE_LINE = re.compile(r"^\s*--\s*(?P<path>(?P<realm>server|client|shared)/[\w/]+\.luau)\s*$")
ANALYZER_LINE = re.compile(r"^(?P<file>.+?)\((?P<line>\d+),(?P<column>\d+)\): (?P<kind>\w+): (?P<message>.*)$")
# Only errors count (TypeError, SyntaxError): lint warnings like LocalUnused don't stop code
# working, and fixing one costs a whole round with the model. A require of a file the answer
# doesn't include (the reader's own module) can't be checked, so it isn't an error here either.
SKIPPED = ("Unknown require", "Cannot require", "unresolved require")
CHECK_SECONDS = 20
# A type spelled out in full can run to thousands of characters; its start says enough.
LONG_TYPE = re.compile(r"'([^'\n]{120,})'")


def shortened(message: str) -> str:
    return LONG_TYPE.sub(lambda long: f"'{long[1][:100]}…'", message)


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
    """Each Luau block, at the path its first line names, or server/block_N.luau without one. A
    path named twice keeps the later block under a path of its own."""
    blocks: list[Block] = []
    for number, match in enumerate(CODE_BLOCK.finditer(answer), 1):
        code = match["code"]
        named = FILE_LINE.match(code.split("\n", 1)[0])
        realm, path = (named["realm"], named["path"]) if named else ("server", f"server/block_{number}.luau")
        if any(block.path == path for block in blocks):
            path = path.replace(".luau", f"_{number}.luau")
        blocks.append(Block(code, realm, path))
    return blocks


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
        counts = reported["kind"].endswith("Error") and not any(skipped in reported["message"] for skipped in SKIPPED)
        if counts:
            problems.append(Problem(reported["file"], int(reported["line"]), shortened(reported["message"])))
    return problems


def run_realm(analyzer: Path, definitions: Path, folder: Path, files: list[str], realm: str) -> str:
    command = [str(analyzer), "--mode=strict", f"--definitions={definitions / f'{realm}.d.luau'}", *files]
    try:
        result = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=CHECK_SECONDS)
    except subprocess.TimeoutExpired:
        return f"{files[0]}(1,1): TypeError: The type check took too long."
    return result.stdout + result.stderr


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
        return [found.get((folder / "mod" / block.path).resolve(), []) for block in blocks]
