"""Checks every key written in an options table in the base mods, the examples, and the docs' code.

luau-analyze lets a table written inline in a call have keys its type doesn't name, so a key that
was renamed or never existed, like `reach = 6` for an interaction's `range`, passes the type check
and only fails when the game runs. This finds those, with the docs assistant's own check
(docs_assistant/options.py), against the declarations in site/src/data/api.json and the types in
the realm definitions check_api.sh builds.

Usage: python tools/option_keys.py <dist/api folder> <api.json>
"""

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent / "docs_assistant"))

import options  # noqa: E402
from reference import reference_from  # noqa: E402

ROOT = Path(__file__).parents[1]
REALMS = ("server", "client", "shared")
CODE_FOLDERS = ("base", "examples", "site/examples")
DOCS = ROOT / "site" / "src" / "content" / "docs"
CODE_BLOCK = re.compile(r"```(?:lua|luau)[^\n]*\n(.*?)```", re.DOTALL)
DECLARED_GLOBAL = re.compile(r"^declare (\w+): (.*)$")
MEMBER = re.compile(r"^(\w+)([.:])(\w+)$")


def declarations_from(members: dict[str, list[dict]]) -> dict[str, list[str]]:
    """Each function and method's declarations by the names code calls it by, like
    site/src/assistant-index.mjs writes them: under its type's name, under each global of that
    type (ServerEntities.spawn as Entities.spawn), and a method under ":name" too."""
    globals_of: dict[str, list[str]] = {}
    for name, forms in members.items():
        if "." in name or ":" in name:
            continue
        for form in forms:
            declared = DECLARED_GLOBAL.match(form["declaration"])
            for type_name in declared[2].split("&") if declared else []:
                globals_of.setdefault(re.sub(r"<.*$", "", type_name.strip()), []).append(name)
    declarations: dict[str, list[str]] = {}

    def add(name: str, line: str):
        kept = declarations.setdefault(name, [])
        if line not in kept:
            kept.append(line)

    for name, forms in members.items():
        parts = MEMBER.match(name)
        first = forms[0]["declaration"]
        if not parts or ("->" not in first and not first.startswith("function")):
            continue
        for form in forms:
            add(name, form["declaration"])
            for global_name in globals_of.get(parts[1], []):
                add(f"{global_name}{parts[2]}{parts[3]}", form["declaration"])
            if parts[2] == ":":
                add(f":{parts[3]}", form["declaration"])
    return declarations


def code_to_check() -> list[tuple[Path, int, str]]:
    """Each piece of Luau to check: its file, the line it starts on, and its code."""
    pieces = []
    for folder in CODE_FOLDERS:
        pieces += [(file, 1, file.read_text(encoding="utf-8")) for file in sorted((ROOT / folder).rglob("*.luau")) if not file.name.endswith(".d.luau")]
    for page in sorted(DOCS.rglob("*.md*")):
        text = page.read_text(encoding="utf-8")
        pieces += [(page, text.count("\n", 0, block.start(1)) + 1, block[1]) for block in CODE_BLOCK.finditer(text)]
    return pieces


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__.strip().splitlines()[-1])
        return 2
    dist, api = Path(sys.argv[1]), Path(sys.argv[2])
    members = json.loads(api.read_text(encoding="utf-8"))
    definitions = [(dist / f"{realm}.d.luau").read_text(encoding="utf-8") for realm in REALMS]
    reference = reference_from(declarations_from(members), {}, definitions)
    wrong = 0
    for file, first_line, code in code_to_check():
        for key in options.wrong_keys(reference, code):
            said = str(key).split(": ", 1)[1]
            print(f"{file.relative_to(ROOT).as_posix()}:{first_line + key.line - 1}: {said}")
            wrong += 1
    if wrong:
        print(f"{wrong} option key(s) that their types don't have. The game rejects or ignores them.")
        return 1
    print("Every options table's keys are in its type")
    return 0


if __name__ == "__main__":
    sys.exit(main())
