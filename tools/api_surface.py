import re
import sys
from dataclasses import dataclass
from itertools import combinations
from pathlib import Path

from luau_definitions import declarations_in

# "tests" is a mod's tests/ folder, where Tests is (api/tests.d.luau). "all" is the three realms
# mods play in, which tests/ files never are alone.
REALMS = ("server", "client", "shared", "tests")
PLAY_REALMS = frozenset(("server", "client", "shared"))
EVERY_REALM = "all"
REALM_NAMES = {"server": "the server", "client": "players' games", "shared": "shared code", "tests": "mod tests"}
REALM_PLACES = {"server": "on the server", "client": "in players' games", "shared": "in shared code", "tests": "in mod tests"}
# tests.d.luau has the server's parts too, for type-checking tests/ files; this has Tests alone.
DEFINITION_FILES = {"tests": "tests_only.d.luau"}


def definitions_of(definitions_folder: Path, realm: str) -> str:
    """A realm's built definitions. A folder without tests_only.d.luau has no Tests, so it reads as empty."""
    path = definitions_folder / DEFINITION_FILES.get(realm, f"{realm}.d.luau")
    if realm in DEFINITION_FILES and not path.exists():
        return ""
    return path.read_text(encoding="utf-8")
LOCK_HEADER = (
    "# Every part of the API that mods can use, and its realms (all: server, client and shared).",
    "# tools/check_api.sh fails when the API stops matching this file. ACCEPT_SURFACE=1 saves it again.",
)
SUBJECT = re.compile(
    r"^(?:export )?type (?P<alias>\w+)"
    r"|^declare extern type (?P<extern>\w+)"
    r"|^declare (?P<global>\w+)"
    r"|^function (?P<method>\w+:\w+)"
    r"|^(?:read |write )?(?P<member>\w+(?:\.\w+|\[[^\]]*\]))"
)

Surface = dict[str, frozenset[str]]
LABEL_WIDTH = max(len("+".join(pair)) for pair in combinations(REALMS, 2))


@dataclass(frozen=True)
class Change:
    subject: str
    before: tuple[str, ...]
    after: tuple[str, ...]


def surface_of(definitions_folder: Path) -> Surface:
    realms_of: dict[str, set[str]] = {}
    for realm in REALMS:
        source = definitions_of(definitions_folder, realm)
        for declaration in declarations_in(source):
            realms_of.setdefault(declaration, set()).add(realm)
    return {declaration: frozenset(realms) for declaration, realms in realms_of.items()}


def subject_of(declaration: str) -> str:
    match = SUBJECT.match(declaration)
    if match is None:
        raise ValueError(f"'{declaration}' isn't a declaration")
    if match["alias"] or match["extern"]:
        return f"type {match['alias'] or match['extern']}"
    return match["global"] or match["method"] or match["member"]


def lock_order(declaration: str) -> tuple[str, bool, str, str]:
    subject = subject_of(declaration)
    name = subject.removeprefix("type ")
    owner = re.split(r"[.:\[]", name)[0]
    return owner, owner != name, subject, declaration


def realm_label(realms: frozenset[str]) -> str:
    return EVERY_REALM if realms == PLAY_REALMS else "+".join(realm for realm in REALMS if realm in realms)


def realms_of_label(label: str) -> frozenset[str]:
    realms = frozenset(PLAY_REALMS if label == EVERY_REALM else label.split("+"))
    if not realms <= set(REALMS):
        raise ValueError(f"it starts with '{label}', not its realms (all, or server, client, and shared joined with +)")
    return realms


def lock_text(surface: Surface) -> str:
    ordered = sorted(surface, key=lock_order)
    lines = [f"{realm_label(surface[declaration]):<{LABEL_WIDTH}} {declaration}" for declaration in ordered]
    return "\n".join([*LOCK_HEADER, *lines]) + "\n"


def read_lock(lock_file: Path) -> Surface:
    surface = {}
    for number, line in enumerate(lock_file.read_text(encoding="utf-8").splitlines(), start=1):
        if line and not line.startswith("#"):
            label, _, declaration = line.partition(" ")
            try:
                surface[declaration.strip()] = realms_of_label(label)
            except ValueError as problem:
                advice = "Save it again with ACCEPT_SURFACE=1."
                raise ValueError(f"{lock_file.name} line {number}: {problem}. {advice}") from None
    return surface


def by_subject_and_realm(surface: Surface) -> dict[tuple[str, str], set[str]]:
    grouped: dict[tuple[str, str], set[str]] = {}
    for declaration, realms in surface.items():
        for realm in realms:
            grouped.setdefault((subject_of(declaration), realm), set()).add(declaration)
    return grouped


def realm_phrase(realms: list[str], words: dict[str, str], lead: str) -> str:
    return "" if set(realms) == PLAY_REALMS else lead + " and ".join(words[realm] for realm in realms)


def change_sentence(change: Change, realms: list[str]) -> str:
    if not change.after:
        return f"{change.subject} was removed{realm_phrase(realms, REALM_NAMES, ' from ')}."
    lines = [f"{change.subject} changed{realm_phrase(realms, REALM_PLACES, ' ')}."]
    lines += [f"    It was:  {declaration}" for declaration in change.before]
    lines += [f"    Now:     {declaration}" for declaration in change.after]
    return "\n".join(lines)


def breaking_changes(locked: Surface, current: Surface) -> list[str]:
    old, new = by_subject_and_realm(locked), by_subject_and_realm(current)
    realms_by_change: dict[Change, list[str]] = {}
    for (subject, realm), declarations in old.items():
        now = new.get((subject, realm), set())
        if declarations <= now:
            continue
        replacements = (now - declarations) or now
        change = Change(subject, tuple(sorted(declarations - now)), tuple(sorted(replacements)))
        realms_by_change.setdefault(change, []).append(realm)
    ordered = sorted(realms_by_change, key=lambda change: lock_order(change.before[0]))
    return [change_sentence(change, sorted(realms_by_change[change], key=REALMS.index)) for change in ordered]


def unlocked_additions(locked: Surface, current: Surface) -> list[str]:
    added = {declaration: realms - locked.get(declaration, frozenset()) for declaration, realms in current.items()}
    ordered = sorted((declaration for declaration in added if added[declaration]), key=lock_order)
    return [f"{realm_label(added[declaration])} {declaration}" for declaration in ordered]


def report(locked: Surface, current: Surface) -> list[str]:
    lines = []
    if changes := breaking_changes(locked, current):
        lines += ["These parts of the API were removed or changed:", *changes]
        lines += ["Mods may use them. Keep the old form working and mark it deprecated (see api/deprecated.toml)."]
        lines += ["If nothing can break (like a new optional option), run again with ACCEPT_SURFACE=1."]
    if additions := unlocked_additions(locked, current):
        lines += ["These parts of the API are new and not in api/surface.lock yet:"]
        lines += [f"    {addition}" for addition in additions]
        lines += ["Run again with ACCEPT_SURFACE=1 to add them, so the check guards them too."]
    return lines


def main(arguments: list[str]) -> int:
    if len(arguments) != 3 or arguments[0] not in ("save", "check"):
        print("Usage: api_surface.py save|check <folder with server, client and shared.d.luau> <lock file>")
        return 2
    action, definitions_folder, lock_file = arguments[0], Path(arguments[1]), Path(arguments[2])
    try:
        current = surface_of(definitions_folder)
        if action == "save":
            lock_file.write_text(lock_text(current), encoding="utf-8", newline="\n")
            print(f"Saved {len(current)} parts of the API to {lock_file.name}")
            return 0
        lines = report(read_lock(lock_file), current)
    except ValueError as problem:
        print(f"The API surface check couldn't run: {problem}")
        return 1
    if lines:
        print("\n".join(lines))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
