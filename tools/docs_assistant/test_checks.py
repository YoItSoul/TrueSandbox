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
import options  # noqa: E402
import reference  # noqa: E402
import search  # noqa: E402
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

    def test_a_method_called_on_its_service_says_to_call_it_on_a_value(self):
        known = verify.load_known(DATA / "api_known.json")
        [unknown] = verify.problems_in(known, "```lua\nCharacters.moveTo(guard, target)\n```")
        self.assertEqual(unknown.name, "Characters.moveTo")
        self.assertIn("character:moveTo(...)", str(unknown))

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


class WordsOnly(unittest.TestCase):
    def test_words_after_the_last_block_go_with_the_code(self):
        import server  # noqa: PLC0415

        known = verify.load_known(DATA / "api_known.json")
        assistant = type("Stand", (), {"knowledge": type("Knows", (), {"known": staticmethod(lambda: known)})()})()
        answer = (
            "Send a remote event from the client.\n\n```lua\n-- client/ask.luau\nprint(1)\n```\n\n"
            "Then spawn it on the server.\n\n```lua\n-- server/spawn.luau\nprint(2)\n```\n\n"
            "Note that `Entities.spawn` only takes a position."
        )
        words = server.Assistant.words_only(assistant, answer)
        self.assertIn("Then spawn it on the server.", words)
        self.assertNotIn("only takes a position", words)
        self.assertEqual(words.count(server.CODE_HELD_BACK), 2)


def keys_flagged(code: str) -> list[str]:
    return [wrong.key for wrong in options.wrong_keys(reference.load_reference(DATA), code)]


class OptionKeyChecks(unittest.TestCase):
    def test_a_made_up_key_in_an_options_table_is_flagged(self):
        code = 'Entities.spawn("crate", vector.create(0, 5, 0), {\n\tcolour = "red",\n\tfrozen = true,\n})'
        [wrong] = options.wrong_keys(reference.load_reference(DATA), code)
        self.assertEqual((wrong.key, wrong.line, wrong.type_name), ("colour", 2, "EntitySpawnOptions"))

    def test_real_keys_and_nested_tables_pass(self):
        code = 'Entities.spawn("crate", at, { tags = { "loot" }, partColors = { lid = red }, frozen = x == 1 })'
        self.assertEqual(keys_flagged(code), [])

    def test_a_method_call_is_matched_to_its_declarations(self):
        self.assertEqual(keys_flagged('preview:play("wave", { lopp = true })'), ["lopp"])

    def test_inherited_fields_pass(self):
        self.assertEqual(keys_flagged('UI.label({ text = "Hi", parent = panel, anchor = "top" })'), [])

    def test_a_function_inside_the_table_is_its_own_code(self):
        code = 'UI.canvas({ width = 4, height = 4, draw = function(paint)\n\tlocal a, b = 1, if x then 2 else 3\n\tif a then b = 2 end\nend, wdth = 3 })'
        self.assertEqual(keys_flagged(code), ["wdth"])

    def test_a_method_declared_as_a_field_taking_self_is_matched(self):
        self.assertEqual(keys_flagged('shot:throw({ model = "crate", speed = 30 })'), [])

    def test_a_local_typed_as_a_table_type_is_checked(self):
        self.assertEqual(keys_flagged('local spawning: EntitySpawnOptions = { frozen = true, colour = "red" }'), ["colour"])

    def test_keys_in_strings_and_comments_are_not_code(self):
        self.assertEqual(keys_flagged('print("Entities.spawn(m, at, { nope = 1 })") -- Entities.spawn(m, at, { no = 1 })'), [])


class SearchChecks(unittest.TestCase):
    def test_a_question_in_a_modders_own_words_finds_the_pages_about_it(self):
        index = search.load_index(DATA / "index.json")
        found = [piece.url for piece in index.best("How do I make an NPC follow the player?", 5)]
        self.assertIn("/api/characters/#following-someone", found)
        self.assertTrue(any(url.startswith("/start/npc/") for url in found), found)


@unittest.skipIf(ANALYZER is None, "LUAU_ANALYZE isn't set")
class CodeChecks(unittest.TestCase):
    def test_definitions_the_analyzer_cant_read_fail_instead_of_passing(self):
        blocks = checking.blocks_in("```lua\n-- server/main.luau\nprint(1)\n```")
        with self.assertRaises(checking.CheckerFailed):
            checking.check_answer(ANALYZER, DATA / "missing", blocks)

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

    def test_a_value_copied_from_a_page_but_never_made_says_to_make_it(self):
        answer = '```lua\n-- server/main.luau\nguard:moveTo(vector.create(1, 0, 0))\n```'
        [problem] = code_problems(answer)["server/main.luau"]
        self.assertIn("`guard` is used here, but nothing in this file makes it", problem)

    def test_a_value_that_may_be_nil_says_how_to_make_it_safe(self):
        # A live answer to "NPC follows player" (2026-12-05): its timer's Connection was typed
        # `Connection?`, and the rewrite repeated the same line when told only "could be nil".
        answer = (
            "```lua\n-- server/main.luau\nlocal function giveDog(player: ServerPlayer)\n"
            "    local dog = Characters.spawn(player.position, { name = \"Dog\" })\n"
            "    local following: Connection? = nil\n"
            "    following = Timers.every(0.5, function()\n"
            "        if not dog:isValid() then\n"
            "            following:disconnect()\n"
            "        end\n"
            "    end)\n"
            "end\n\nEvents.PlayerSpawned:connect(giveDog)\n```"
        )
        problems = code_problems(answer)["server/main.luau"]
        self.assertTrue(problems)
        self.assertTrue(all("may be nil here" in problem for problem in problems), problems)
        self.assertIn("`local following: Connection`", problems[0])

    def test_a_typed_local_never_given_a_value_is_sent_back(self):
        unmade = checking.Block("local guard: Character -- made elsewhere\nguard:moveTo(vector.zero)\n", "server", "server/main.luau")
        made_later = checking.Block("local following: Connection\nfollowing = Timers.every(1, function() end)\n", "server", "server/main.luau")
        self.assertEqual([problem.line for problem in checking.unmade_locals(unmade)], [1])
        self.assertEqual(checking.unmade_locals(made_later), [])

    def test_game_logic_on_the_servers_frame_event_is_sent_back(self):
        server = checking.Block("Events.Update:connect(function() end)\n", "server", "server/main.luau")
        client = checking.Block("Events.Update:connect(function() end)\n", "client", "client/hud.luau")
        self.assertEqual([problem.line for problem in checking.frame_problems(server)], [1])
        self.assertEqual(checking.frame_problems(client), [])

    def test_a_first_line_saying_what_the_file_is_for_still_names_it(self):
        answer = (
            "```lua\n-- shared/modes.luau: run on both sides, so players' games predict the mode.\n"
            'Movement.defineMode("moon", { gravityScale = 0.16 })\nreturn {}\n```\n\n'
            '```lua\n-- server/main.luau\nlocal Modes = require("../shared/modes")\nprint(Modes)\n```'
        )
        self.assertEqual(code_problems(answer), {"shared/modes.luau": [], "server/main.luau": []})

    def test_a_shared_file_that_returns_nothing_says_to_return_something(self):
        answer = (
            '```lua\n-- shared/modes.luau\nMovement.defineMode("moon", { gravityScale = 0.16 })\n```\n\n'
            '```lua\n-- server/main.luau\nlocal Modes = require("../shared/modes")\nprint(Modes)\n```'
        )
        [problem] = code_problems(answer)["server/main.luau"]
        self.assertIn("doesn't return a value", problem)

    def test_a_require_path_from_the_mods_root_says_the_path_from_the_file(self):
        answer = (
            '```lua\n-- shared/modes.luau\nreturn table.freeze({ MOON = Movement.defineMode("moon", {}) })\n```\n\n'
            '```lua\n-- server/main.luau\nlocal Modes = require("shared/modes")\nprint(Modes)\n```'
        )
        [problem] = code_problems(answer)["server/main.luau"]
        self.assertIn('the answer\'s shared/modes.luau is "../shared/modes"', problem)

    def test_a_path_under_the_strict_line_still_names_the_file(self):
        answer = '```lua\n--!strict\n-- client/hud.luau\nprint(UI.screenSize())\n```'
        self.assertEqual(list(code_problems(answer)), ["client/hud.luau"])

    def test_a_path_above_the_block_names_its_file(self):
        answer = "`client/hud.luau`:\n```lua\nprint(UI.screenSize())\n```"
        self.assertEqual(list(code_problems(answer)), ["client/hud.luau"])

    def test_a_wrong_argument_count_fails(self):
        answer = '```lua\n-- server/main.luau\nTimers.every(10)\n```'
        self.assertTrue(code_problems(answer)["server/main.luau"])


if __name__ == "__main__":
    unittest.main()
