import os
import sys
import tempfile
import unittest
from pathlib import Path

MODDING = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(MODDING / "tools"))

import docs_code

ANALYZER = os.environ.get("LUAU_ANALYZE", "")
DEFINITIONS = MODDING / "dist" / "api"
FENCE = "```"


def failures_on(page_text: str) -> list[str]:
    with tempfile.TemporaryDirectory() as folder:
        page = Path(folder) / "page.mdx"
        page.write_text(page_text, encoding="utf-8")
        pages = [docs_code.blocks_in(page)]
        failures = [docs_code.check_realm(ANALYZER, DEFINITIONS, realm, pages) for realm in docs_code.REALMS]
    return [str(failure).split("page.mdx", 1)[1] for realm_failures in failures for failure in realm_failures]


def page(*lines: str) -> str:
    return "\n".join(["---", "title: Test", "---", "", *lines]) + "\n"


class DocsCodeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        if not ANALYZER or not (DEFINITIONS / "server.d.luau").is_file():
            raise RuntimeError("Set LUAU_ANALYZE and build the definitions first (tools/check_api.sh does both)")

    def test_a_mistake_is_reported_at_its_line_on_the_page(self) -> None:
        failures = failures_on(page("<Realms server />", "", f"{FENCE}lua", "local count: number = 1", 'count = "two"', FENCE))
        self.assertEqual(len(failures), 1)
        self.assertTrue(failures[0].startswith(":9:"), failures[0])
        self.assertIn("(server): TypeError", failures[0])

    def test_a_block_is_checked_in_every_realm_its_section_lists(self) -> None:
        failures = failures_on(page("<Realms server client />", "", f"{FENCE}lua", 'UI.label({ text = "hi" })', FENCE))
        self.assertEqual(len(failures), 1)
        self.assertIn("(server)", failures[0])

    def test_a_block_can_name_its_own_realm(self) -> None:
        self.assertEqual(failures_on(page("<Realms server client />", "", f"{FENCE}lua client", 'UI.label({ text = "hi" })', FENCE)), [])

    def test_given_names_are_declared_before_the_block(self) -> None:
        block = [f'{FENCE}lua server given="player: ServerPlayer, reason: string"', "player:kick(reason)", FENCE]
        self.assertEqual(failures_on(page(*block)), [])

    def test_fragments_are_left_out(self) -> None:
        self.assertEqual(failures_on(page(f"{FENCE}lua fragment", "effects = { muzzle = 1 },", FENCE)), [])

    def test_a_block_that_shows_an_error_must_have_one(self) -> None:
        self.assertEqual(failures_on(page(f"{FENCE}lua client error", "LocalPlayer.health = 100", FENCE)), [])
        failures = failures_on(page(f"{FENCE}lua client error", "print(LocalPlayer.health)", FENCE))
        self.assertEqual(len(failures), 1)
        self.assertIn("marked as showing an error", failures[0])

    def test_titled_files_can_require_the_files_before_them(self) -> None:
        shared = [f'{FENCE}lua title="shared/limits.luau"', "return table.freeze({ most = 5 })", FENCE]
        server = [f'{FENCE}lua title="server/use.luau"', 'local Limits = require("../shared/limits")', "print(Limits.most + 1)", FENCE]
        self.assertEqual(failures_on(page(*shared, "", *server)), [])

    def test_a_mistake_in_a_required_file_is_reported_at_its_own_line(self) -> None:
        shared = [f'{FENCE}lua title="shared/limits.luau"', 'local most: number = "five"', "return { most = most }", FENCE]
        server = [f'{FENCE}lua title="server/use.luau"', 'local Limits = require("../shared/limits")', "print(Limits.most)", FENCE]
        failures = failures_on(page(*shared, "", *server))
        self.assertEqual(sorted(failure.split(" ")[1] for failure in failures), ["(server):", "(shared):"])
        self.assertTrue(all(failure.startswith(":6:") for failure in failures), failures)

    def test_a_block_with_no_realm_is_refused(self) -> None:
        with self.assertRaises(ValueError) as refusal:
            failures_on(page(f"{FENCE}lua", "print(1)", FENCE))
        self.assertIn("say which realm", str(refusal.exception))


if __name__ == "__main__":
    unittest.main()
