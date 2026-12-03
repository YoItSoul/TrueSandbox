"""Type-checks the Luau the assistant writes, the way check_api.sh checks the docs' own code.

Each code block names its file on its first line (`-- server/main.luau`), and that folder is the
realm it runs in. The block is checked in strict mode against that realm's definitions, which the
site's build writes beside the index. A check can't prove code works, and it misses some mistakes
(a wrong key in an options table can pass), but it does catch members that don't exist, wrong
argument types, and code in the wrong realm.
"""

import re
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

CODE_BLOCK = re.compile(r"```(?:lua|luau)[^\n]*\n(?P<code>.*?)```", re.DOTALL)
FILE_LINE = re.compile(r"^\s*--\s*(?P<realm>server|client|shared)/(?P<path>[\w/]+\.luau)\s*$")
ANALYZER_LINE = re.compile(r"^(?P<file>.+?)\((?P<line>\d+),(?P<column>\d+)\): (?P<kind>\w+): (?P<message>.*)$")
# Only errors count (TypeError, SyntaxError): lint warnings like LocalUnused don't stop code
# working, and fixing one costs a whole round with the model. A block can only be checked alone,
# so what it asks of its mod's other files isn't an error here either.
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


@dataclass(frozen=True)
class Problem:
    line: int
    message: str

    def __str__(self) -> str:
        return f"line {self.line}: {self.message}"


def blocks_in(answer: str) -> list[Block]:
    blocks = []
    for match in CODE_BLOCK.finditer(answer):
        code = match["code"]
        first = code.split("\n", 1)[0]
        named = FILE_LINE.match(first)
        blocks.append(Block(code, named["realm"] if named else "server"))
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
                problems[-1] = Problem(last.line, f"{last.message} {shortened(line.strip())}")
            continue
        counts = reported["kind"].endswith("Error") and not any(skipped in reported["message"] for skipped in SKIPPED)
        if counts:
            problems.append(Problem(int(reported["line"]), shortened(reported["message"])))
    return problems


def check(analyzer: Path, definitions: Path, block: Block) -> list[Problem]:
    """What's wrong with one block, or [] when it passes."""
    with tempfile.TemporaryDirectory() as folder:
        file = Path(folder) / block.realm / "main.luau"
        file.parent.mkdir()
        file.write_text(block.code, encoding="utf-8")
        command = [str(analyzer), "--mode=strict", f"--definitions={definitions / f'{block.realm}.d.luau'}", str(file)]
        try:
            result = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=CHECK_SECONDS)
        except subprocess.TimeoutExpired:
            return [Problem(1, "The type check took too long.")]
    return problems_in(result.stdout + result.stderr)
