"""Checks every API name an answer mentions, in its words and in its code.

The site's build writes api_known.json: every `Head.member` a mod can write, where a head is an API
global (`Net`, `Entities`), an API type (`ServerEntity`), or a Luau library (`math`, `string`),
with the libraries' functions as their docs pages list them, since mods get only those. A
mention like `Net.sendToAll` or `math.sum`, whose head is one of those and whose member isn't, is
a name that doesn't exist.

Where it looks:
- In code, every mention. Code can't hide from the type checker by making its own `Events` or
  `Entities`, so a local, a parameter, or a loop variable named like an API global or a Luau
  library is a problem too: it would shadow the real one, and nothing about it could be checked.
- In the answer's words, every mention in backticks. Outside backticks, only a lowercase member
  (`Net.broadcast`) or one followed by "(", since "Storage. The" or "Storage.The" is English.
  `something:name()` is checked there too: the name has to be a method of some API type, a
  string method, or one the answer's own code defines. In code, the type checker (checking.py)
  knows each value's type, so it checks methods better than a name list can.

For each name that doesn't exist, it looks up the closest real ones, by spelling and by the words
in the name: `Entities.spwn` finds `Entities.spawn`. A name can be wrong in meaning rather than
spelling (`Net.sendToAll` for `Net.broadcast`), so the server also searches the docs for its words.
"""

import difflib
import json
import re
from dataclasses import dataclass
from pathlib import Path

MENTION = re.compile(r"\b([A-Za-z_]\w*)([.:])([A-Za-z_]\w*)(\s*\()?")
METHOD_CALL = re.compile(r"\b[A-Za-z_]\w*:([A-Za-z_]\w*)\s*\(")
DEFINED_HERE = re.compile(r"\bfunction\s+[\w.]+[.:]([A-Za-z_]\w*)|\b([A-Za-z_]\w*)\s*=\s*function\b")
CODE_BLOCK = re.compile(r"```[^\n]*\n(.*?)(?:```|$)", re.DOTALL)
BACKTICKED = re.compile(r"`([^`\n]+)`")
LOCAL_NAMES = re.compile(r"\blocal\s+(?:function\s+)?([A-Za-z_][\w\s,:<>?{}|]*?)(?==|\(|$)", re.MULTILINE)
PARAMETERS = re.compile(r"\bfunction\b[^(\n]*\(([^)]*)\)")
LOOP_NAMES = re.compile(r"\bfor\s+([\w\s,]+?)\s+(?:in|=)\b")
NAME = re.compile(r"^\s*([A-Za-z_]\w*)")
WORD_PART = re.compile(r"[A-Z]?[a-z0-9]+|[A-Z]+(?![a-z])")
MOST_SUGGESTIONS = 4


@dataclass(frozen=True)
class Known:
    heads: dict[str, frozenset[str]]
    methods: frozenset[str]
    globals: frozenset[str]


def load_known(path: Path) -> Known:
    data = json.loads(path.read_text(encoding="utf-8"))
    heads = {head: frozenset(names) for head, names in data["heads"].items()}
    return Known(heads, frozenset(data["methods"]), frozenset(data["globals"]))


@dataclass(frozen=True)
class Unknown:
    name: str
    closest: tuple[str, ...]
    said: str = ""

    def __str__(self) -> str:
        if self.said:
            return self.said
        said = f"`{self.name}` isn't in the API or in Luau's libraries."
        return f"{said} The closest real names: {', '.join(self.closest)}." if self.closest else said


def word_parts(name: str) -> set[str]:
    return {part.lower() for part in WORD_PART.findall(name)}


def closest(candidates, wanted: str) -> list[str]:
    """Real names near `wanted`: close in spelling first, then sharing a word with it."""
    pool = sorted(candidates)
    spelled = difflib.get_close_matches(wanted, pool, n=MOST_SUGGESTIONS, cutoff=0.55)
    wanted_parts = word_parts(wanted)
    sharing = [name for name in pool if word_parts(name) & wanted_parts]
    return list(dict.fromkeys(spelled + sharing))[:MOST_SUGGESTIONS]


def unknown_mentions(known: Known, text: str, only_named_like_code: bool) -> list[Unknown]:
    """`Head.member` and `Head:member` mentions whose head is known and member isn't. With
    `only_named_like_code`, a capitalized member not followed by "(" is taken for English."""
    unknown = []
    for head, separator, member, called in MENTION.findall(text):
        members = known.heads.get(head)
        if members is None or member in members or (only_named_like_code and member[0].isupper() and not called):
            continue
        near = tuple(f"{head}{separator}{name}" for name in closest(members, member))
        unknown.append(Unknown(f"{head}{separator}{member}", near, method_advice(known, head, separator, member)))
    return unknown


def method_advice(known: Known, head: str, separator: str, member: str) -> str:
    """For `Characters.moveTo` where `moveTo` is a method of a value (a `Character`), the way to
    call it: on one of them, with a colon."""
    if separator != "." or member not in known.methods:
        return ""
    owners = sorted(owner for owner, names in known.heads.items() if member in names and owner != head and owner[:1].isupper())
    if not owners:
        return ""
    owner = owners[0]
    value = owner[:1].lower() + owner[1:]
    return (
        f"`{head}.{member}` isn't in the API. `{member}` is a method of a `{owner}`, so call it on one "
        f"with a colon, like `{value}:{member}(...)`, where `{value}` is a `{owner}` your code made or was given."
    )


def unknown_methods(known: Known, words: str, defined: set[str]) -> list[Unknown]:
    names = [name for name in METHOD_CALL.findall(words) if name not in known.methods and name not in defined]
    return [Unknown(f":{name}()", tuple(f":{near}()" for near in closest(known.methods, name))) for name in names]


def names_made_in(code: str) -> list[str]:
    """Every name the code makes for itself: locals, function parameters, and loop variables."""
    lists = LOCAL_NAMES.findall(code) + PARAMETERS.findall(code) + LOOP_NAMES.findall(code)
    found = [NAME.match(part) for listed in lists for part in listed.split(",")]
    return [match[1] for match in found if match]


def shadowed_globals(known: Known, code: str) -> list[Unknown]:
    return [
        Unknown(name, (), f"The code makes its own `{name}`, but `{name}` is already a global every mod has. Use the global as it is: don't require it, assign it, or name anything else `{name}`.")
        for name in names_made_in(code)
        if name in known.globals
    ]


def problems_in(known: Known, answer: str) -> list[Unknown]:
    """Each name in the answer that isn't in the API or Luau, and each global the code shadows,
    once."""
    code = "\n".join(CODE_BLOCK.findall(answer))
    words = CODE_BLOCK.sub(" ", answer)
    backticked = " ".join(BACKTICKED.findall(words))
    defined = {name for pair in DEFINED_HERE.findall(answer) for name in pair if name}
    found = [
        *shadowed_globals(known, code),
        *unknown_mentions(known, code, False),
        *unknown_mentions(known, backticked, False),
        *unknown_mentions(known, BACKTICKED.sub(" ", words), True),
        *unknown_methods(known, words, defined),
    ]
    return list({unknown.name: unknown for unknown in found}.values())
