"""Checks the keys of the options tables the assistant's code writes out, which the type check misses.

Luau lets a table written inline in a call have keys its type doesn't name, as long as every
field the type needs is there, so `Entities.spawn("crate", at, { colour = "red" })` passes though
EntitySpawnOptions has no colour. Here each call to an API function or method is matched to its
declarations, and each table written in the place of an options argument (a type ending in
Options, Definition, Settings, or Style) has its keys checked against that type's fields, from the
realm definitions the build writes, with the fields of the types it's joined to with &. A key
passes if any declaration of the name has it, and a type that takes any key (one with an indexer,
or one of several with |) isn't checked.
"""

import difflib
import re
from dataclasses import dataclass

from luau_text import blanked, bodies_masked, top_level_parts
from reference import TABLE_ARGUMENTS, Reference, arguments_of

CALL = re.compile(r"\b([A-Z]\w*)\.([A-Za-z_]\w*)\s*\(|:([A-Za-z_]\w*)\s*\(")
KEY = re.compile(r"^\s*([A-Za-z_]\w*)\s*=(?!=)")
OWN_TYPE = re.compile(r"\btype\s+([A-Za-z_]\w*)")
TYPED_TABLE = re.compile(r"\blocal\s+[A-Za-z_]\w*\s*:\s*([A-Z]\w*)\??\s*=\s*\{")


@dataclass(frozen=True)
class WrongKey:
    line: int
    key: str
    type_name: str
    fields: tuple[str, ...]

    def __str__(self) -> str:
        closest = difflib.get_close_matches(self.key, self.fields, n=1, cutoff=0.5)
        said = f"Did you mean `{closest[0]}`? " if closest else ""
        return f"line {self.line}: `{self.key}` isn't a field of {self.type_name}. {said}Its fields are {', '.join(self.fields)}."


def table_types_taken(declaration: str) -> dict[int, str]:
    """Which arguments of a declaration are options tables, by their place in a call: a method's
    self isn't written between the brackets, so it doesn't count."""
    arguments = arguments_of(declaration).strip()
    if arguments.startswith("(") and arguments.endswith(")"):
        arguments = arguments[1:-1]
    parts, _ = top_level_parts(arguments + ")", 0, ")")
    written = [arguments[begun:ended].strip() for begun, ended in parts]
    if written and re.match(r"self\b", written[0]):
        written = written[1:]
    taken = {}
    for position, argument in enumerate(written):
        typed = argument.split(":", 1)[-1].strip().rstrip("?").strip()
        if re.fullmatch(r"[A-Z]\w*", typed) and typed.endswith(TABLE_ARGUMENTS):
            taken[position] = typed
    return taken


def wrong_keys(reference: Reference, code: str) -> list[WrongKey]:
    """Each key of an options table in `code` that its type doesn't have: a table written in the
    place of an options argument, or as the value of a local typed as a table type."""
    text = blanked(code)
    found: list[WrongKey] = []
    for call in CALL.finditer(text):
        name = f"{call[1]}.{call[2]}" if call[1] else f":{call[3]}"
        by_position: dict[int, dict[str, tuple[str, ...]]] = {}
        for declaration in reference.declarations.get(name, []):
            for position, type_name in table_types_taken(declaration).items():
                if reference.fields.get(type_name):
                    by_position.setdefault(position, {})[type_name] = field_names(reference, type_name)
        if not by_position:
            continue
        after = bodies_masked(text[call.end() :])
        arguments, _ = top_level_parts(after, 0, ")")
        for position, types in by_position.items():
            if position < len(arguments) and after[slice(*arguments[position])].strip().startswith("{"):
                opened = call.end() + after.index("{", arguments[position][0]) + 1
                found += keys_not_in(text, opened, types)
    own_types = set(OWN_TYPE.findall(text))
    for typed in TYPED_TABLE.finditer(text):
        if reference.fields.get(typed[1]) and typed[1] not in own_types:
            found += keys_not_in(text, typed.end(), {typed[1]: field_names(reference, typed[1])})
    return sorted(found, key=lambda wrong: wrong.line)


def field_names(reference: Reference, type_name: str) -> tuple[str, ...]:
    return tuple(field.split(":", 1)[0] for field in reference.fields[type_name])


def keys_not_in(text: str, opened: int, types: dict[str, tuple[str, ...]]) -> list[WrongKey]:
    """The keys of the table that starts at `opened` (just after its "{") that none of `types`
    has. Code inside a function in the table is left out, so its own `a = b` isn't a key."""
    inside = bodies_masked(text[opened:])
    allowed = {field for fields in types.values() for field in fields}
    type_name, fields = next(iter(types.items()))
    wrong = []
    for begun, ended in top_level_parts(inside, 0, "}")[0]:
        key = KEY.match(inside[begun:ended])
        if key and key[1] not in allowed:
            line = text.count("\n", 0, opened + begun + key.start(1)) + 1
            wrong.append(WrongKey(line, key[1], type_name, fields))
    return wrong
