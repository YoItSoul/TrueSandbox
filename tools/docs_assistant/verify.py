"""Checks every API name an answer mentions, in its words and in its code.

The site's build writes api_known.json: every `Head.member` a mod can write, where a head is an API
global (`Net`, `Entities`), an API type (`ServerEntity`), or a Luau library (`math`, `string`),
with the libraries' functions as their docs pages list them, since mods get only those. A
mention like `Net.sendToAll` or `math.sum`, whose head is one of those and whose member isn't, is
a name that doesn't exist.

In the answer's words, `something:name()` is checked too: the name has to be a method of some API
type, a string method, or one the answer's own code defines. In code, the type checker
(checking.py) knows each value's type, so it checks methods better than a name list can.

For each name that doesn't exist, it looks up the closest real ones, by spelling and by the words
in the name: `Entities.spwn` finds `Entities.spawn`. A name can be wrong in meaning rather than
spelling (`Net.sendToAll` for `Net.broadcast`), so the server also searches the docs for its words.
"""

import difflib
import json
import re
from dataclasses import dataclass
from pathlib import Path

MENTION = re.compile(r"\b([A-Za-z_]\w*)\s*([.:])\s*([A-Za-z_]\w*)")
METHOD_CALL = re.compile(r"\b[A-Za-z_]\w*:([A-Za-z_]\w*)\s*\(")
DEFINED_HERE = re.compile(r"\bfunction\s+[\w.]+[.:]([A-Za-z_]\w*)|\b([A-Za-z_]\w*)\s*=\s*function\b")
CODE_FENCE = re.compile(r"```.*?(?:```|$)", re.DOTALL)
WORD_PART = re.compile(r"[A-Z]?[a-z0-9]+|[A-Z]+(?![a-z])")
MOST_SUGGESTIONS = 4


@dataclass(frozen=True)
class Known:
    heads: dict[str, frozenset[str]]
    methods: frozenset[str]


def load_known(path: Path) -> Known:
    data = json.loads(path.read_text(encoding="utf-8"))
    heads = {head: frozenset(names) for head, names in data["heads"].items()}
    return Known(heads, frozenset(data["methods"]))


@dataclass(frozen=True)
class Unknown:
    name: str
    closest: tuple[str, ...]

    def __str__(self) -> str:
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


def unknown_mentions(known: Known, text: str) -> list[Unknown]:
    """`Head.member` and `Head:member` mentions, anywhere, whose head is known and member isn't."""
    unknown = []
    for head, separator, member in MENTION.findall(text):
        members = known.heads.get(head)
        if members is not None and member not in members:
            near = tuple(f"{head}{separator}{name}" for name in closest(members, member))
            unknown.append(Unknown(f"{head}{separator}{member}", near))
    return unknown


def unknown_methods(known: Known, words: str, defined: set[str]) -> list[Unknown]:
    names = [name for name in METHOD_CALL.findall(words) if name not in known.methods and name not in defined]
    return [Unknown(f":{name}()", tuple(f":{near}()" for near in closest(known.methods, name))) for name in names]


def problems_in(known: Known, answer: str) -> list[Unknown]:
    """Each name in the answer that isn't in the API or Luau, once."""
    words = CODE_FENCE.sub(" ", answer)
    defined = {name for pair in DEFINED_HERE.findall(answer) for name in pair if name}
    found = unknown_mentions(known, answer) + unknown_methods(known, words, defined)
    return list({unknown.name: unknown for unknown in found}.values())
