import re
from dataclasses import dataclass

EXPERIMENTAL_MARK = "experimental"
TOKEN = re.compile(r"\s+|--.*|\"[^\"]*\"|'[^']*'|->|\.\.\.|[A-Za-z_]\w*|\d+(?:\.\d+)?|.")
OPENERS = {"(": ")", "{": "}", "[": "]", "<": ">"}
CLOSERS = set(OPENERS.values())
STATEMENT_STARTS = {"export", "declare", "type"}
ACCESS = {"read", "write"}
SEPARATORS = {",", ";"}
TIGHT_AFTER = {"(", "[", "<", "."}
TIGHT_BEFORE = {")", "]", ">", ",", ":", "?", "."}
TABLE_PLACEHOLDER = "{...}"


@dataclass(frozen=True)
class Token:
    text: str
    line: int


def is_name(text: str) -> bool:
    return text[0].isalpha() or text[0] == "_"


def tokenize(source: str) -> tuple[list[Token], set[int]]:
    tokens, experimental_lines = [], set()
    for line_number, line in enumerate(source.splitlines(), start=1):
        for match in TOKEN.finditer(line):
            text = match.group()
            if text.startswith("--"):
                if text[2:].strip().startswith(EXPERIMENTAL_MARK):
                    experimental_lines.add(line_number)
            elif not text.isspace():
                tokens.append(Token(text, line_number))
    return tokens, experimental_lines


def depth_change(token: Token) -> int:
    return 1 if token.text in OPENERS else -1 if token.text in CLOSERS else 0


def closing_index(tokens: list[Token], open_index: int) -> int:
    depth = 0
    for index in range(open_index, len(tokens)):
        depth += depth_change(tokens[index])
        if depth == 0:
            return index
    raise ValueError(f"line {tokens[open_index].line}: '{tokens[open_index].text}' is never closed")


def top_level_indexes(tokens: list[Token], texts: set[str]) -> list[int]:
    indexes, depth = [], 0
    for index, token in enumerate(tokens):
        if depth == 0 and token.text in texts:
            indexes.append(index)
        depth += depth_change(token)
    return indexes


def split_at(tokens: list[Token], starts: list[int]) -> list[list[Token]]:
    bounds = [0, *starts, len(tokens)]
    return [tokens[start:end] for start, end in zip(bounds, bounds[1:]) if start < end]


def needs_space(previous: str, current: str) -> bool:
    if previous in TIGHT_AFTER or current in TIGHT_BEFORE:
        return False
    if current in ("<", "(") and is_name(previous):
        return False
    if (previous, current) in ((">", "("), ("{", "}")):
        return False
    return not ("..." in (previous, current) and (is_name(previous) or is_name(current)))


def canonical_text(tokens: list[Token]) -> str:
    texts = [token.text for token in tokens]
    kept = [
        "," if text == ";" else text
        for text, following in zip(texts, [*texts[1:], ""])
        if not (text in SEPARATORS and following in (")", "}"))
    ]
    pieces = kept[:1]
    for previous, current in zip(kept, kept[1:]):
        pieces.append(f" {current}" if needs_space(previous, current) else current)
    return "".join(pieces)


def is_experimental(tokens: list[Token], experimental_lines: set[int]) -> bool:
    return any(line in experimental_lines for line in range(tokens[0].line, tokens[-1].line + 1))


def statements_of(tokens: list[Token]) -> list[list[Token]]:
    starts, depth, in_extern_body = [], 0, False
    for index, token in enumerate(tokens):
        follows_keyword = index > 0 and tokens[index - 1].text in ("export", "extern")
        if depth == 0 and not in_extern_body and token.text in STATEMENT_STARTS and not follows_keyword:
            starts.append(index)
        depth += depth_change(token)
        if depth == 0 and token.text in ("with", "end"):
            in_extern_body = token.text == "with"
    return split_at(tokens, starts)


def field_declaration(owner: str, member: list[Token]) -> str | None:
    access = ""
    if member[0].text in ACCESS and len(member) > 1 and member[1].text != ":":
        access, member = f"{member[0].text} ", member[1:]
    if member[0].text == "[":
        type_start = closing_index(member, 0) + 1
        name = canonical_text(member[:type_start])
    elif is_name(member[0].text):
        type_start, name = 1, f".{member[0].text}"
    else:
        return None
    if type_start >= len(member) - 1 or member[type_start].text != ":":
        return None
    return f"{access}{owner}{name}: {canonical_text(member[type_start + 1 :])}"


def record_declarations(owner: str, inside: list[Token], experimental_lines: set[int]) -> list[str] | None:
    declarations = []
    for member in split_at(inside, top_level_indexes(inside, SEPARATORS)):
        member = member[1:] if member[0].text in SEPARATORS else member
        if not member:
            continue
        declaration = field_declaration(owner, member)
        if declaration is None:
            return None
        if not is_experimental(member, experimental_lines):
            declarations.append(declaration)
    return declarations


def sole_record_start(body: list[Token]) -> int | None:
    tables = top_level_indexes(body, {"{"})
    if len(tables) != 1 or top_level_indexes(body, {"|"}) or closing_index(body, tables[0]) != len(body) - 1:
        return None
    return tables[0]


def table_declarations(heading: str, owner: str, body: list[Token], experimental_lines: set[int]) -> list[str]:
    record_start = sole_record_start(body)
    if record_start is not None:
        members = record_declarations(owner, body[record_start + 1 : -1], experimental_lines)
        if members is not None:
            outline = canonical_text([*body[:record_start], Token(TABLE_PLACEHOLDER, 0)])
            return [f"{heading} {outline}", *members]
    return [f"{heading} {canonical_text(body)}"]


def alias_declarations(statement: list[Token], experimental_lines: set[int]) -> list[str]:
    equals = top_level_indexes(statement, {"="})[0]
    owner = statement[2 if statement[0].text == "export" else 1].text
    heading = f"{canonical_text(statement[:equals])} ="
    return table_declarations(heading, owner, statement[equals + 1 :], experimental_lines)


def is_extern_member_start(body: list[Token], index: int) -> bool:
    text = body[index].text
    following = body[index + 1].text if index + 1 < len(body) else ""
    if text in ACCESS or text == "function":
        return following != ":"
    return is_name(text) and following == ":" and body[index - 1].text not in ACCESS


def method_declaration(owner: str, member: list[Token]) -> str:
    parameters_start = top_level_indexes(member, {"("})[0]
    parameters_end = closing_index(member, parameters_start)
    parameters = member[parameters_start + 1 : parameters_end]
    if parameters and parameters[0].text == "self":
        parameters = parameters[2:] if len(parameters) > 1 and parameters[1].text == "," else parameters[1:]
    answer = member[parameters_end + 1 :]
    returns = f": {canonical_text(answer[1:])}" if answer else ""
    name = canonical_text(member[1:parameters_start])
    return f"function {owner}:{name}({canonical_text(parameters)}){returns}"


def extern_member_declaration(owner: str, member: list[Token]) -> str:
    if member[0].text == "function":
        return method_declaration(owner, member)
    declaration = field_declaration(owner, member)
    if declaration is None:
        raise ValueError(f"line {member[0].line}: '{canonical_text(member)}' isn't a field or method of {owner}")
    return declaration


def extern_declarations(statement: list[Token], experimental_lines: set[int]) -> list[str]:
    body_start = next(index for index, token in enumerate(statement) if token.text == "with")
    owner, body = statement[3].text, statement[body_start + 1 : -1]
    starts, depth = [], 0
    for index, token in enumerate(body):
        if depth == 0 and index > 0 and is_extern_member_start(body, index):
            starts.append(index)
        depth += depth_change(token)
    members = [member for member in split_at(body, starts) if not is_experimental(member, experimental_lines)]
    heading = canonical_text(statement[:body_start])
    return [heading, *(extern_member_declaration(owner, member) for member in members)]


def declarations_in(source: str) -> list[str]:
    tokens, experimental_lines = tokenize(source)
    declarations = []
    for statement in statements_of(tokens):
        if statement[0].line in experimental_lines:
            continue
        if statement[0].text != "declare":
            declarations += alias_declarations(statement, experimental_lines)
        elif statement[1].text == "extern":
            declarations += extern_declarations(statement, experimental_lines)
        else:
            name = statement[1].text
            declarations += table_declarations(f"declare {name}:", name, statement[3:], experimental_lines)
    return declarations
