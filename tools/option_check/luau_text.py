"""Reading Luau text without running it: code with its strings and comments set aside, the parts of a
bracketed list, and the full set of fields a table type has, through the types it's joined to with &.
"""

import re

OPENS = "({["
CLOSES = ")}]"
FIELD = re.compile(r"^\s*(?:read\s+|write\s+)?([A-Za-z_]\w*)\s*:")
TYPE_START = re.compile(r"^export type (\w+)(<[^=\n]*>)?\s*=", re.MULTILINE)
NAME = re.compile(r"[A-Za-z_]\w*")


def blanked(code: str) -> str:
    """The code with its strings and comments turned to spaces, the same length, so brackets and
    commas inside them don't count and every offset still points at the same place."""
    out = list(code)
    i = 0
    while i < len(code):
        if code.startswith("--", i):
            long = re.match(r"--\[(=*)\[", code[i:])
            end = code.find(f"]{long[1]}]", i) + len(long[1]) + 2 if long else code.find("\n", i)
            end = len(code) if end < i + 2 else end
        elif code[i] in "\"'`":
            end = i + 1
            while end < len(code) and code[end] != code[i] and code[end] != "\n":
                end += 2 if code[end] == "\\" else 1
            end = min(end + 1, len(code))
        elif re.match(r"\[=*\[", code[i:]):
            level = re.match(r"\[(=*)\[", code[i:])[1]
            found = code.find(f"]{level}]", i)
            end = len(code) if found < 0 else found + len(level) + 2
        else:
            i += 1
            continue
        for at in range(i, end):
            if out[at] != "\n":
                out[at] = " "
        i = end
    return "".join(out)


def top_level_parts(text: str, start: int, closing: str, separators: str = ",;") -> tuple[list[tuple[int, int]], int]:
    """The (start, end) of each part between `start` and the bracket that closes there, split at
    `separators` outside any inner brackets, and where that bracket is."""
    parts, depth, begun = [], 0, start
    for at in range(start, len(text)):
        character = text[at]
        if character in OPENS:
            depth += 1
        elif character in CLOSES:
            if depth == 0:
                if character == closing:
                    parts.append((begun, at))
                return parts, at
            depth -= 1
        elif character in separators and depth == 0:
            parts.append((begun, at))
            begun = at + 1
    return parts, len(text)


def split_top(text: str, separator: str) -> list[str]:
    parts, _ = top_level_parts(text + ")", 0, ")", separator)
    return [text[begun:ended].strip() for begun, ended in parts]


def type_declarations(definitions: str) -> dict[str, str]:
    """Each exported type's name and what it's declared as, read from a .d.luau file. A type runs
    on over the next lines while a bracket is open or the line goes on with & or |."""
    text = blanked(definitions)
    declared = {}
    for start in TYPE_START.finditer(text):
        if start[2]:
            continue
        depth, at = 0, start.end()
        while at < len(text):
            character = text[at]
            if character in OPENS:
                depth += 1
            elif character in CLOSES:
                depth -= 1
            elif character == "\n" and depth == 0:
                so_far = text[start.end() : at].strip()
                following = text[at + 1 :].lstrip()
                if so_far and not so_far.endswith(("&", "|", "=")) and not following.startswith(("&", "|")):
                    break
            at += 1
        declared[start[1]] = re.sub(r"\s+", " ", text[start.end() : at]).strip()
    return declared


def table_fields(declared: dict[str, str]) -> dict[str, tuple[str, ...]]:
    """Every table type's fields, as "name: type", with those of the types it's joined to with &.
    A type that takes any key (it has an indexer), that's one of several (|), or that's built from
    something else isn't included: no list of its keys would be whole."""
    resolved: dict[str, tuple[str, ...] | None] = {}

    def fields_of(name: str, seen: frozenset[str]) -> tuple[str, ...] | None:
        if name in resolved:
            return resolved[name]
        if name not in declared or name in seen:
            return None
        found: list[str] = []
        for part in split_top(declared[name], "&"):
            if len(split_top(part, "|")) > 1:
                found = None
                break
            part = part.rstrip("?").strip()
            more = fields_of(part, seen | {name}) if NAME.fullmatch(part) else own_fields(part)
            if more is None:
                found = None
                break
            found += [field for field in more if field.split(":", 1)[0] not in {each.split(":", 1)[0] for each in found}]
        resolved[name] = tuple(found) if found else None
        return resolved[name]

    return {name: fields for name in declared if (fields := fields_of(name, frozenset())) is not None}


def own_fields(table: str) -> tuple[str, ...] | None:
    """The fields written in one table type, "{ read a: number, b: string? }", or None if it takes
    any key or isn't a table."""
    if not (table.startswith("{") and table.endswith("}")):
        return None
    parts, end = top_level_parts(table, 1, "}")
    if end != len(table) - 1:
        return None
    fields = []
    for begun, ended in parts:
        part = table[begun:ended].strip()
        if part.startswith("["):
            return None
        field = FIELD.match(part)
        if field:
            fields.append(re.sub(r"^(?:read|write)\s+", "", part))
    return tuple(fields)


WORD = re.compile(r"[A-Za-z_]\w*")
# The words before which an `if` is an expression (`x = if a then b else c`), which has no end.
EXPRESSION_BEFORE = ("return", "and", "or", "not", "in")
EXPRESSION_CHARACTERS = "=(,{[+-*/%^#<>~.:"


def bodies_masked(text: str) -> str:
    """`text` (already blanked) with what's inside every function, do block, and if statement
    turned to spaces, so a table written around a function, like UI.canvas({ draw = function()
    local a, b = ... end }), has only its own keys and commas left at its top level."""
    out = list(text)
    stack: list[int] = []
    for word in WORD.finditer(text):
        name = word[0]
        if name == "if" and starts_expression(text, word.start()):
            continue
        if name in ("function", "do", "if", "repeat"):
            stack.append(word.end())
        elif name in ("end", "until") and stack:
            begun = stack.pop()
            if not stack:
                for at in range(begun, word.start()):
                    if out[at] != "\n":
                        out[at] = " "
    return "".join(out)


def starts_expression(text: str, at: int) -> bool:
    before = text[:at].rstrip()
    if not before:
        return False
    if before[-1] in EXPRESSION_CHARACTERS:
        return True
    last = re.search(r"[A-Za-z_]\w*$", before)
    return bool(last) and last[0] in EXPRESSION_BEFORE
