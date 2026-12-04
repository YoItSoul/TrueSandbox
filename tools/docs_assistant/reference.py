"""The exact declarations of the API names a piece of text uses, for the model to write against.

Most mistakes a checked answer makes are arguments: too many, too few, or the wrong type. The docs
excerpts show examples, but not always every argument, so with each question the model also gets
the declaration of every API function and method the excerpts mention, and the fields of the
table types those take (their options). A rewrite gets the same for the code that failed and for
the real names closest to the wrong ones. Both files come from the site's build
(site/src/assistant-index.mjs), from the API's own definitions.
"""

import json
import re
from dataclasses import dataclass
from pathlib import Path

from luau_text import table_fields, type_declarations
from verify import MENTION, METHOD_CALL

TYPE_NAME = re.compile(r"\b[A-Z]\w+\b")
MOST_DECLARATIONS = 40
MOST_SHAPES = 16
MOST_SHAPE_CHARACTERS = 1200
GLOBAL_LINE = re.compile(r"^(\w+) \(([^)]*)\):")
# The tables a caller writes out field by field. Values like a Player are passed whole, so their
# fields don't help write the call.
TABLE_ARGUMENTS = ("Options", "Definition", "Settings", "Style")
REALMS = ("server", "client", "shared")


@dataclass(frozen=True)
class Reference:
    declarations: dict[str, list[str]]
    shapes: dict[str, str]
    # Each table type's whole set of fields, with those of the types it's joined to with &, read
    # from the realms' definitions. A type in more than one realm has the fields it has in any.
    fields: dict[str, tuple[str, ...]]


def load_reference(folder: Path) -> Reference:
    """The reference the site's build writes beside the index."""
    declarations = json.loads((folder / "api_declarations.json").read_text(encoding="utf-8"))
    shapes = json.loads((folder / "api_shapes.json").read_text(encoding="utf-8"))
    definitions = [(folder / f"{realm}.d.luau").read_text(encoding="utf-8") for realm in REALMS]
    return reference_from(declarations, shapes, definitions)


def reference_from(declarations: dict[str, list[str]], shapes: dict[str, str], definitions: list[str]) -> Reference:
    """A reference from the API's declarations, by name, and the text of each realm's
    definitions. A method declared as a field taking self, like "Shot.throw: (self: Shot, ...)",
    is called as shot:throw(...), so it's listed under ":throw" too."""
    declarations = {name: list(lines) for name, lines in declarations.items()}
    for name, lines in list(declarations.items()):
        for line in lines:
            method = declarations.setdefault(f":{name.split('.')[-1]}", []) if "." in name and "(self" in line else None
            if method is not None and line not in method:
                method.append(line)
    fields: dict[str, tuple[str, ...]] = {}
    for text in definitions:
        for name, found in table_fields(type_declarations(text)).items():
            names = {field.split(":", 1)[0] for field in fields.get(name, ())}
            fields[name] = (*fields.get(name, ()), *(field for field in found if field.split(":", 1)[0] not in names))
    return Reference(declarations, shapes, fields)


def shape_of(reference: Reference, name: str) -> str:
    """A table type written out with all its fields, or as api_shapes.json has it."""
    fields = reference.fields.get(name)
    return f"{{ {', '.join(fields)} }}" if fields else reference.shapes.get(name, "")


def names_used(text: str) -> list[str]:
    mentioned = [f"{head}{separator}{member}" for head, separator, member, _ in MENTION.findall(text)]
    return list(dict.fromkeys(mentioned + [f":{name}" for name in METHOD_CALL.findall(text)]))


def arguments_of(declaration: str) -> str:
    """Just the arguments of a declaration: "(model: string, options: EntitySpawnOptions?)" out
    of "ServerEntities.spawn: (model: string, ...) -> ServerEntity", leaving out its owner and
    what it gives back."""
    if declaration.startswith("function "):
        return declaration.split("(", 1)[-1].rsplit("):", 1)[0]
    return declaration.split(": ", 1)[-1].rsplit("->", 1)[0]


def reference_for(reference: Reference, text: str, extra_names: tuple[str, ...] = ()) -> str:
    """The declarations of the API names in `text` (and `extra_names`), then the fields of the
    table types they take as arguments, or "" when it uses none."""
    lines: list[str] = []
    for name in [*extra_names, *names_used(text)]:
        lines += [line for line in reference.declarations.get(name.rstrip("()"), []) if line not in lines]
    lines = lines[:MOST_DECLARATIONS]
    taken = " ".join(arguments_of(line) for line in lines)
    types = [name for name in dict.fromkeys(TYPE_NAME.findall(taken)) if shape_of(reference, name) and name.endswith(TABLE_ARGUMENTS)]
    shapes = [f"{name}: {shape_of(reference, name)[:MOST_SHAPE_CHARACTERS]}" for name in types[:MOST_SHAPES]]
    if not lines:
        return ""
    said = "\n".join(lines)
    return f"{said}\n\nFields of the table types they take:\n" + "\n".join(shapes) if shapes else said


def globals_line(names_text: str) -> str:
    """Every API global with the realms it's in, like "Net (server, client, shared)", from
    api_names.txt's first part."""
    realms: dict[str, list[str]] = {}
    for line in names_text.split("\n\n")[0].splitlines():
        found = GLOBAL_LINE.match(line)
        if found:
            kept = realms.setdefault(found[1], [])
            kept += [realm for realm in found[2].split("/") if realm not in kept]
    return ", ".join(f"{name} ({', '.join(where)})" for name, where in realms.items())
