"""The API as the docs site reads it: every part of it, with its realms and declarations.

Writes site/src/data/api.json from the built definitions (dist/api/<realm>.d.luau), with the same
reading of them as api/surface.lock, plus the parts marked experimental, which the lock leaves out.
The site shows each member page's signature and realms from it, and fails to build if a page names
a member that isn't there, so a page can't drift from the API. tools/check_api.sh writes it again
each time it runs.

    api_members.py <folder with server, client and shared.d.luau> <file to write>
"""

import json
import re
import sys
from pathlib import Path

from api_surface import REALMS, subject_of
from luau_definitions import EXPERIMENTAL_MARK, declarations_in

EXPERIMENTAL_COMMENT = re.compile(rf"--\s*{EXPERIMENTAL_MARK}\b")

Members = dict[str, dict[str, dict]]


def experimental_kept(source: str) -> str:
    return EXPERIMENTAL_COMMENT.sub("--", source)


def note(members: Members, declaration: str, realm: str, is_experimental: bool) -> None:
    entry = members.setdefault(subject_of(declaration), {}).setdefault(
        declaration, {"declaration": declaration, "realms": [], "experimental": is_experimental}
    )
    if realm not in entry["realms"]:
        entry["realms"].append(realm)


def members_of(definitions_folder: Path) -> Members:
    members: Members = {}
    for realm in REALMS:
        source = (definitions_folder / f"{realm}.d.luau").read_text(encoding="utf-8")
        stable = set(declarations_in(source))
        for declaration in declarations_in(experimental_kept(source)):
            note(members, declaration, realm, declaration not in stable)
    return members


def as_json(members: Members) -> str:
    ordered = {
        subject: sorted(forms.values(), key=lambda form: form["declaration"])
        for subject, forms in sorted(members.items())
    }
    return json.dumps(ordered, indent="\t", ensure_ascii=False) + "\n"


def main(arguments: list[str]) -> int:
    if len(arguments) != 2:
        print("Usage: api_members.py <folder with server, client and shared.d.luau> <file to write>")
        return 2
    definitions_folder, written = Path(arguments[0]), Path(arguments[1])
    try:
        members = members_of(definitions_folder)
    except ValueError as problem:
        print(f"The API's members couldn't be read: {problem}")
        return 1
    written.parent.mkdir(parents=True, exist_ok=True)
    written.write_text(as_json(members), encoding="utf-8", newline="\n")
    print(f"Wrote {len(members)} parts of the API to {written.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
