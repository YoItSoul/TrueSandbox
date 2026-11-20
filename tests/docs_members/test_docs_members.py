import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))

import api_members
import docs_members

DEFINITIONS = {
    "shared": "",
    "server": "",
    "client": """
export type UIThingOptions = {
    read text: string,
}

declare extern type UIThing with
    text: string
    function destroy(self): ()
end

declare UI: {
    thing: (options: UIThingOptions) -> UIThing,
    other: () -> (), -- experimental
}
""",
}


def page(member: str, covers: str = "", related: str = "") -> str:
    lines = ["---", "title: A page", f"member: {member}"]
    if covers:
        lines.append(f"covers: [{covers}]")
    if related:
        lines.append(f"related: [{related}]")
    return "\n".join([*lines, "---", "", "Text.", ""])


class DocsMembersTests(unittest.TestCase):
    def setUp(self) -> None:
        self.folder = tempfile.TemporaryDirectory()
        root = Path(self.folder.name)
        for realm, source in DEFINITIONS.items():
            (root / f"{realm}.d.luau").write_text(source, encoding="utf-8")
        self.api = json.loads(api_members.as_json(api_members.members_of(root)))
        self.docs = root / "docs"
        self.docs.mkdir()

    def tearDown(self) -> None:
        self.folder.cleanup()

    def write(self, name: str, text: str) -> None:
        (self.docs / name).write_text(text, encoding="utf-8")

    def problems(self) -> list[str]:
        return docs_members.problems_in(self.api, self.docs)

    def test_experimental_parts_are_read_and_marked(self) -> None:
        self.assertTrue(self.api["UI.other"][0]["experimental"])
        self.assertFalse(self.api["UI.thing"][0]["experimental"])
        self.assertEqual(self.api["UI.thing"][0]["realms"], ["client"])

    def test_a_type_on_a_page_covers_its_fields_but_not_its_methods(self) -> None:
        self.write("thing.mdx", page("UI.thing", "UIThing, UIThingOptions"))
        self.write("other.mdx", page("UI.other"))
        self.assertEqual(self.problems(), ["UIThing:destroy has no docs page. Add one, or name it in a page's covers."])

    def test_every_part_on_a_page_passes(self) -> None:
        self.write("thing.mdx", page("UI.thing", "UIThing, UIThingOptions", "UIThing:destroy"))
        self.write("other.mdx", page("UI.other"))
        self.write("destroy.mdx", page("UIThing:destroy"))
        self.assertEqual(self.problems(), [])

    def test_a_name_not_in_the_api_is_a_problem(self) -> None:
        self.write("thing.mdx", page("UI.thingy"))
        self.assertIn("thing.mdx names UI.thingy, which isn't in the API.", self.problems())

    def test_two_pages_cant_document_the_same_part(self) -> None:
        self.write("a.mdx", page("UI.thing"))
        self.write("b.mdx", page("UI.other", "UI.thing"))
        self.assertIn("b.mdx and a.mdx both document UI.thing: keep it on one page.", self.problems())

    def test_related_needs_a_page(self) -> None:
        self.write("thing.mdx", page("UI.thing", related="UI.other"))
        self.assertIn("thing.mdx lists UI.other as related, but no page documents it.", self.problems())


if __name__ == "__main__":
    unittest.main()
