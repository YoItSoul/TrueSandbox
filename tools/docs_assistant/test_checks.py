"""Tests for the checks every answer passes before it's shown, from mistakes real answers made.

Run from the repository root after building the site, which writes site/dist/assistant:
  LUAU_ANALYZE=<luau-analyze> python -m unittest discover tools/docs_assistant
The code checks are skipped without LUAU_ANALYZE.
"""

import os
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

import checking  # noqa: E402
import verify  # noqa: E402

DATA = Path(__file__).parents[2] / "site" / "dist" / "assistant"
ANALYZER = Path(os.environ.get("LUAU_ANALYZE", "")) if os.environ.get("LUAU_ANALYZE") else None


def names_flagged(answer: str) -> list[str]:
    return [unknown.name for unknown in verify.problems_in(verify.load_known(DATA / "api_known.json"), answer)]


def code_problems(answer: str) -> dict[str, list[str]]:
    assert ANALYZER is not None
    blocks = checking.blocks_in(answer)
    found = checking.check_answer(ANALYZER, DATA, blocks)
    return {block.path: [problem.message for problem in problems] for block, problems in zip(blocks, found)}


class NameChecks(unittest.TestCase):
    def test_a_made_up_member_is_flagged_with_the_closest_real_one(self):
        known = verify.load_known(DATA / "api_known.json")
        [unknown] = verify.problems_in(known, "Use `Entities.spwn` here.")
        self.assertEqual(unknown.name, "Entities.spwn")
        self.assertIn("Entities.spawn", unknown.closest)

    def test_real_members_and_luau_library_functions_pass(self):
        self.assertEqual(names_flagged("Use `Net.broadcast`, `Events.PlayerJoined`, `math.floor`, and `vector.create`."), [])

    def test_methods_declared_as_fields_taking_self_pass(self):
        self.assertEqual(names_flagged("Call `spawning:disconnect()` to stop, and `Events.PlayerJoined:connect(onJoin)`."), [])

    def test_a_luau_function_mods_dont_get_is_flagged(self):
        self.assertEqual(names_flagged("Use `vector.new(1, 2, 3)`."), ["vector.new"])

    def test_a_sentence_ending_on_a_global_is_english(self):
        self.assertEqual(names_flagged("Keep it with Storage.The score stays. Then use Storage. That's all."), [])

    def test_a_lowercase_member_outside_backticks_is_still_checked(self):
        self.assertEqual(names_flagged("Call Net.sendToAll with the message."), ["Net.sendToAll"])

    def test_code_that_makes_its_own_global_is_flagged(self):
        answer = '```lua\n-- server/main.luau\nlocal Events = require("shared/events")\nfor _, math in ipairs({}) do end\n```'
        self.assertEqual(sorted(names_flagged(answer)), ["Events", "math"])


@unittest.skipIf(ANALYZER is None, "LUAU_ANALYZE isn't set")
class CodeChecks(unittest.TestCase):
    def test_a_type_shared_through_a_shared_file_passes(self):
        answer = (
            "```lua\n-- shared/notes.luau\nexport type Note = { text: string }\nreturn {}\n```\n\n"
            '```lua\n-- client/hud.luau\nlocal Notes = require("../shared/notes")\nlocal note: Notes.Note = { text = "hi" }\nprint(note.text)\n```'
        )
        self.assertEqual(code_problems(answer), {"shared/notes.luau": [], "client/hud.luau": []})

    def test_a_require_of_a_file_the_answer_leaves_out_fails(self):
        answer = '```lua\n-- server/main.luau\nlocal Mine = require("./mine")\nprint(Mine)\n```'
        [problem] = code_problems(answer)["server/main.luau"]
        self.assertIn("doesn't include", problem)

    def test_a_path_above_the_block_names_its_file(self):
        answer = "`client/hud.luau`:\n```lua\nprint(UI.screenSize())\n```"
        self.assertEqual(list(code_problems(answer)), ["client/hud.luau"])

    def test_a_wrong_argument_count_fails(self):
        answer = '```lua\n-- server/main.luau\nTimers.every(10)\n```'
        self.assertTrue(code_problems(answer)["server/main.luau"])


if __name__ == "__main__":
    unittest.main()
