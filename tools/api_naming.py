"""Checks the names in api/surface.lock against the naming rules (start/naming.mdx in the docs).

Members are camelCase and events PascalCase, types are PascalCase and never end in Info or Data,
a number that holds a time ends in Seconds, getX is only the reader beside a setX, a function
takes no true/false as a plain argument, and limits start with max or min. Names marked
deprecated in api/*.d.luau pass, since they're on their way out.

    api_naming.py <api folder> <lock file>
"""

import re
import sys
from pathlib import Path

from api_surface import read_lock

CAMEL = re.compile(r"^[a-z][a-zA-Z0-9]*$")
PASCAL = re.compile(r"^[A-Z][a-zA-Z0-9]*$")
TYPE_LINE = re.compile(r"^(?:export type|declare extern type) (\w+)")
GLOBAL_LINE = re.compile(r"^declare (\w+):")
METHOD_LINE = re.compile(r"^function (\w+):(\w+)(\(.*)$")
MEMBER_LINE = re.compile(r"^(?:read |write )?(\w+)\.(\w+): (.*)$")
DEPRECATED_NAME = re.compile(r"^\s*(?:export type |declare extern type |read |write |function )?(\w+)")
LIMIT = re.compile(r"^most(?:[A-Z]|$)|^top[A-Z]|^(?:minimum|maximum)|[a-z](?:Min|Max)$")
TIME_WORD = re.compile(r"(?:Every|Interval|Timeout|Cooldown|Fade|Wait|Ms|Time)$|^(?:fade|every|interval|timeout|cooldown)$")
NUMBER = re.compile(r"^number\??$")
LUAU_GLOBALS = {"print", "require", "vector"}
# Readers whose setter takes more than one thing, so it has another name.
SET_ELSEWHERE = {
    "getInterestTiers": "Session.setInterestReach(meters, tiers) sets them",
    "getReachMeters": "Voice.setReach(reach, meters) sets it",
    "getRestPose": "the model gives it; it reads beside getPose and setPose",
}


def deprecated_names(api_folder: Path) -> set[str]:
    names = set()
    for file in api_folder.glob("*.d.luau"):
        for line in file.read_text(encoding="utf-8").splitlines():
            if "-- deprecated" in line or "deprecated:" in line:
                if match := DEPRECATED_NAME.match(line):
                    names.add(match[1])
    return names


def parameters_of(signature: str) -> list[str]:
    start = signature.find("(")
    if start < 0:
        return []
    depth, current, found = 0, "", []
    for letter in signature[start + 1 :]:
        if letter in "({<[":
            depth += 1
        elif letter in ")}>]":
            if depth == 0:
                break
            depth -= 1
        if letter == "," and depth == 0:
            found.append(current.strip())
            current = ""
            continue
        current += letter
    if current.strip():
        found.append(current.strip())
    return [parameter for parameter in found if not parameter.startswith("self")]


def is_function(type_text: str) -> bool:
    return type_text.lstrip("<").startswith("(") or re.match(r"^<[^>]*>\s*\(", type_text) is not None


def boolean_parameters(parameters: list[str]) -> list[str]:
    return [parameter for parameter in parameters if re.fullmatch(r"\w+: boolean\??", parameter)]


class Members:
    def __init__(self) -> None:
        self.readers: dict[str, dict[str, int]] = {}

    def add(self, owner: str, name: str, parameter_count: int) -> None:
        self.readers.setdefault(owner, {})[name] = parameter_count

    def problems(self, deprecated: set[str], api_text: str) -> list[str]:
        found = []
        for owner, functions in self.readers.items():
            for name, count in functions.items():
                if name in deprecated:
                    continue
                setter = "set" + name[3:]
                has_setter = setter in functions or re.search(rf"\b{setter}\b", api_text) or name in SET_ELSEWHERE
                if re.match(r"^get[A-Z]", name) and count == 0 and not has_setter:
                    found.append(f"{owner}.{name} reads a setting with no {owner}.set{name[3:]}: name a plain question with a noun, like Session.current().")
                if re.match(r"^set[A-Z]", name):
                    bare = name[3].lower() + name[4:]
                    if functions.get(bare) == 0 and bare not in deprecated:
                        found.append(f"{owner}.{bare} reads what {owner}.{name} sets: call it get{name[3:]}.")
        return found


def member_problems(owner: str, name: str, type_text: str, deprecated: set[str]) -> list[str]:
    if name in deprecated or name.startswith("__"):
        return []
    found = []
    full = f"{owner}.{name}"
    if owner.endswith("Events"):
        if not PASCAL.match(name):
            found.append(f"{full} is an event: name it in PascalCase, like PlayerJoined.")
    elif not CAMEL.match(name):
        found.append(f"{full} should be camelCase.")
    if LIMIT.search(name):
        found.append(f"{full} is a limit: start it with max or min, like maxHealth.")
    if NUMBER.match(type_text) and TIME_WORD.search(name):
        found.append(f"{full} holds a time: end it in Seconds, like reloadSeconds.")
    for parameter in boolean_parameters(parameters_of(type_text) if is_function(type_text) else []):
        found.append(f"{full} takes {parameter} as a plain argument: use two functions or an options table.")
    return found


def problems_in(surface: dict, deprecated: set[str], api_text: str) -> list[str]:
    found, members = [], Members()
    for declaration in sorted(surface):
        if match := TYPE_LINE.match(declaration):
            name = match[1]
            if name in deprecated:
                continue
            if not PASCAL.match(name):
                found.append(f"type {name} should be PascalCase.")
            if name.endswith(("Info", "Data")):
                found.append(f"type {name} ends in {name[-4:]}: use Descriptor, Options, or Settings.")
        elif match := GLOBAL_LINE.match(declaration):
            name = match[1]
            if not PASCAL.match(name) and name not in LUAU_GLOBALS and name not in deprecated:
                found.append(f"{name} is a service: name it in PascalCase.")
        elif match := METHOD_LINE.match(declaration):
            owner, name, signature = match[1], match[2], match[3]
            found += member_problems(owner, name, signature, deprecated)
            members.add(owner, name, len(parameters_of(signature)))
        elif match := MEMBER_LINE.match(declaration):
            owner, name, type_text = match[1], match[2], match[3]
            found += member_problems(owner, name, type_text, deprecated)
            if is_function(type_text):
                members.add(owner, name, len(parameters_of(type_text)))
    return found + members.problems(deprecated, api_text)


def main(arguments: list[str]) -> int:
    if len(arguments) != 2:
        print("Usage: api_naming.py <api folder> <lock file>")
        return 2
    api_folder, lock_file = Path(arguments[0]), Path(arguments[1])
    api_text = "\n".join(file.read_text(encoding="utf-8") for file in sorted(api_folder.glob("*.d.luau")))
    found = problems_in(read_lock(lock_file), deprecated_names(api_folder), api_text)
    if found:
        print("These names don't follow the naming rules (start/naming.mdx in the docs):")
        print("\n".join(f"    {problem}" for problem in found))
        return 1
    print("Every name follows the naming rules")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
