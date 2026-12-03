import json
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

REALMS = ("server", "client", "shared", "tests")
FRAGMENT = "fragment"
SHOWS_ERROR = "error"
OPENING_FENCE = re.compile(r"^(?P<indent>[ \t]*)(?P<ticks>`{3,})(?:lua|luau)(?:\s+(?P<meta>.*))?$")
REALMS_COMPONENT = re.compile(r"<Realms\b(?P<realms>[^>]*?)/>")
META_OPTION = re.compile(r'(?P<key>\w+)="(?P<value>[^"]*)"|(?P<word>[\w-]+)')
GIVEN_PUNCTUATION = re.compile(r"->|[(){}\[\]<>,]")
MOD_FILE = re.compile(r"^(?:server|client|shared|tests)/[\w/]+\.luau$")
ANALYZER_LINE = re.compile(r"^(?P<file>.+?)\((?P<line>\d+),(?P<column>\d+)\): (?P<kind>\w+): (?P<message>.*)$")
FAILURE_KINDS = {"TypeError", "SyntaxError"}
MEMBER_LINE = re.compile(r"^member:\s*['\"]?(?P<name>[^'\"]+?)['\"]?\s*$")


@dataclass(frozen=True)
class Block:
    page: Path
    first_line: int
    code: tuple[str, ...]
    meta: str
    section_realms: tuple[str, ...]


@dataclass(frozen=True)
class WrittenMods:
    folder: Path
    block_of_mod: dict[str, Block]

    def block_of(self, file: str) -> Block:
        path = Path(file)
        if path.is_absolute():
            path = path.resolve().relative_to(self.folder.resolve())
        return self.block_of_mod[path.parts[0]]


@dataclass(frozen=True)
class Failure:
    block: Block
    realm: str
    line: int
    column: int
    text: str

    def __str__(self) -> str:
        return f"{self.block.page.as_posix()}:{self.line}:{self.column} ({self.realm}): {self.text}"


def closing_fence(lines: list[str], start: int, ticks: str) -> int | None:
    for index in range(start, len(lines)):
        stripped = lines[index].strip()
        if stripped.startswith(ticks) and not stripped.strip("`"):
            return index
    return None


def unindented(line: str, indent: int) -> str:
    return line[min(indent, len(line) - len(line.lstrip())) :]


def member_realms(lines: list[str], members: dict[str, list[dict]]) -> tuple[str, ...]:
    """A member page's code runs in the realms its member is in, as src/data/api.json says."""
    named = next((found["name"] for line in lines[:20] if (found := MEMBER_LINE.match(line))), None)
    if named is not None and named not in members:
        named = f"type {named}"
    if named is None or named not in members:
        return ()
    realms = {realm for form in members[named] for realm in form["realms"]}
    return tuple(realm for realm in REALMS if realm in realms)


def blocks_in(page: Path, members: dict[str, list[dict]] | None = None) -> list[Block]:
    lines = page.read_text(encoding="utf-8").splitlines()
    blocks, section_realms, index = [], member_realms(lines, members or {}), 0
    while index < len(lines):
        if component := REALMS_COMPONENT.search(lines[index]):
            section_realms = tuple(realm for realm in REALMS if realm in component["realms"].split())
        if fence := OPENING_FENCE.match(lines[index]):
            end = closing_fence(lines, index + 1, fence["ticks"])
            if end is None:
                raise ValueError(f"{page.as_posix()}:{index + 1}: this code block is never closed")
            code = tuple(unindented(line, len(fence["indent"])) for line in lines[index + 1 : end])
            blocks.append(Block(page, index + 2, code, fence["meta"] or "", section_realms))
            index = end
        index += 1
    return blocks


def meta_options(block: Block) -> tuple[set[str], dict[str, str]]:
    words, values = set(), {}
    for option in META_OPTION.finditer(block.meta):
        if option["word"]:
            words.add(option["word"])
        else:
            values[option["key"]] = option["value"]
    return words, values


def title_of(block: Block) -> str:
    return meta_options(block)[1].get("title", "")


def realms_to_check(block: Block) -> tuple[str, ...]:
    words = meta_options(block)[0]
    if FRAGMENT in words:
        return ()
    named = tuple(realm for realm in REALMS if realm in words)
    title_realm = title_of(block).split("/")[0]
    realms = named or ((title_realm,) if title_realm in REALMS else block.section_realms)
    if not realms:
        raise ValueError(
            f"{block.page.as_posix()}:{block.first_line}: say which realm this code runs in "
            "(```lua server, client or shared), or mark it ```lua fragment if it isn't whole code"
        )
    return realms


def given_declarations(block: Block) -> list[str]:
    given = meta_options(block)[1].get("given", "")
    names, depth, start = [], 0, 0
    for match in GIVEN_PUNCTUATION.finditer(given):
        if match.group() in "({[<":
            depth += 1
        elif match.group() in ")}]>":
            depth -= 1
        elif match.group() == "," and depth == 0:
            names.append(given[start : match.start()])
            start = match.end()
    names.append(given[start:])
    return [f"local {name.strip()}" for name in names if name.strip()]


def checked_source(block: Block) -> str:
    declarations = given_declarations(block)
    padding = [""] * (block.first_line - 1 - len(declarations))
    return "\n".join([*padding, *declarations, *block.code]) + "\n"


def file_in_mod(block: Block, realm: str) -> str:
    title = title_of(block)
    return title if MOD_FILE.match(title) else f"{realm}/line_{block.first_line}.luau"


def mod_files(block: Block, realm: str, page_blocks: list[Block]) -> dict[str, str]:
    earlier_files = [earlier for earlier in page_blocks if earlier.first_line < block.first_line]
    files = {title_of(file): checked_source(file) for file in earlier_files if MOD_FILE.match(title_of(file))}
    files[file_in_mod(block, realm)] = checked_source(block)
    return files


def write_mods(folder: Path, realm: str, pages: list[list[Block]]) -> dict[str, Block]:
    blocks_by_file = {}
    for page_blocks in pages:
        for block in (block for block in page_blocks if realm in realms_to_check(block)):
            mod = folder / str(len(blocks_by_file))
            for path, source in mod_files(block, realm, page_blocks).items():
                (mod / path).parent.mkdir(parents=True, exist_ok=True)
                (mod / path).write_text(source, encoding="utf-8")
            blocks_by_file[f"{mod.name}/{file_in_mod(block, realm)}"] = block
    return blocks_by_file


def analyzer_reports(output: str) -> list[tuple[re.Match[str], list[str]]]:
    reports: list[tuple[re.Match[str], list[str]]] = []
    for line in output.splitlines():
        if reported := ANALYZER_LINE.match(line):
            reports.append((reported, []))
        elif reports:
            reports[-1][1].append(line)
    return reports


def failures_in(output: str, mods: WrittenMods, realm: str) -> list[Failure]:
    failures: dict[tuple[Path, str, str, str], Failure] = {}
    for reported, more_lines in analyzer_reports(output):
        if reported["kind"] in FAILURE_KINDS:
            block = mods.block_of(reported["file"])
            text = "\n    ".join([f"{reported['kind']}: {reported['message']}", *more_lines])
            place = (block.page, reported["line"], reported["column"], text)
            failures.setdefault(place, Failure(block, realm, int(reported["line"]), int(reported["column"]), text))
    return list(failures.values())


def with_shown_errors_expected(failures: list[Failure], blocks: list[Block], realm: str) -> list[Failure]:
    showing_errors = {block for block in blocks if SHOWS_ERROR in meta_options(block)[0]}
    failed = {failure.block for failure in failures}
    unexpected = [failure for failure in failures if failure.block not in showing_errors]
    not_failing = sorted(showing_errors - failed, key=lambda block: block.first_line)
    message = "it's marked as showing an error, but it type-checks"
    return unexpected + [Failure(block, realm, block.first_line, 1, message) for block in not_failing]


def check_realm(analyzer: str, definitions: Path, realm: str, pages: list[list[Block]]) -> list[Failure]:
    with tempfile.TemporaryDirectory() as folder:
        blocks_by_file = write_mods(Path(folder), realm, pages)
        mods = WrittenMods(Path(folder), {file.split("/")[0]: block for file, block in blocks_by_file.items()})
        command = [analyzer, "--mode=strict", f"--definitions={definitions / f'{realm}.d.luau'}", *blocks_by_file]
        result = subprocess.run(command, cwd=folder, capture_output=True, text=True, encoding="utf-8")
        failures = failures_in(result.stdout + result.stderr, mods, realm)
    if result.returncode != 0 and not failures:
        raise ValueError(f"luau-analyze failed without saying where:\n{result.stdout}{result.stderr}")
    return with_shown_errors_expected(failures, list(blocks_by_file.values()), realm)


def main(arguments: list[str]) -> int:
    if len(arguments) != 3:
        print("Usage: docs_code.py <luau-analyze> <folder with server, client and shared.d.luau> <docs folder>")
        return 2
    analyzer, definitions, docs = arguments[0], Path(arguments[1]).resolve(), Path(arguments[2])
    try:
        members_file = docs.parent.parent / "data" / "api.json"
        members = json.loads(members_file.read_text(encoding="utf-8")) if members_file.exists() else {}
        pages = [blocks_in(page, members) for page in sorted(docs.rglob("*.mdx"))]
        failures = [failure for realm in REALMS for failure in check_realm(analyzer, definitions, realm, pages)]
    except ValueError as problem:
        print(problem)
        return 1
    blocks = [block for page_blocks in pages for block in page_blocks]
    fragments = sum(1 for block in blocks if not realms_to_check(block))
    print(f"Type-checked {len(blocks) - fragments} code blocks on the docs pages ({fragments} marked fragment)")
    for failure in sorted(failures, key=lambda failure: (failure.block.page, failure.line, failure.realm)):
        print(failure)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
