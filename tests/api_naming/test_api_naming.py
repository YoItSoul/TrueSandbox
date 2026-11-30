import sys
import unittest
from pathlib import Path

MODDING = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(MODDING / "tools"))

import api_naming

EVERYWHERE = frozenset({"server", "client", "shared"})


def problems(*declarations: str, deprecated: tuple[str, ...] = (), api_text: str = "") -> list[str]:
    surface = {declaration: EVERYWHERE for declaration in declarations}
    return api_naming.problems_in(surface, set(deprecated), api_text)


class NamingRules(unittest.TestCase):
    def test_good_names_pass(self):
        self.assertEqual(
            problems(
                "export type WeaponDescriptor = {...}",
                "read WeaponDescriptor.reloadSeconds: number",
                "read WeaponDescriptor.maxAmmo: number",
                "UI.setTheme: (theme: UIThemeSettings) -> ()",
                "UI.getTheme: () -> UITheme",
                "Session.current: () -> CurrentSession?",
                "ServerEvents.PlayerJoined: Signal<ServerPlayer>",
                "function ServerPlayer:useFreedom(freedom: string): (boolean, string?)",
            ),
            [],
        )

    def test_member_capitals(self):
        self.assertTrue(problems("read Thing.MaxAmmo: number"))
        self.assertTrue(problems("ServerEvents.playerJoined: Signal<ServerPlayer>"))

    def test_type_names(self):
        self.assertTrue(problems("export type ToolInfo = {...}"))
        self.assertTrue(problems("export type SaveData = {...}"))
        self.assertTrue(problems("export type weaponOptions = {...}"))

    def test_times_end_in_seconds(self):
        self.assertTrue(problems("read EntityDefinition.thinkEvery: number?"))
        self.assertTrue(problems("read Options.fade: number?"))
        self.assertEqual(problems("read Options.duration: number?"), [])

    def test_limits_start_with_max_or_min(self):
        for name in ("mostPlayers", "topSpeed", "zoomMin", "minimum"):
            self.assertTrue(problems(f"read Options.{name}: number?"), name)

    def test_no_true_or_false_as_a_plain_argument(self):
        self.assertTrue(problems("Profiler.setDetailed: (enabled: boolean) -> ()"))
        self.assertTrue(problems("function ServerZone:setOpenFor(person: ServerPlayer, isOpen: boolean): ()"))
        self.assertEqual(problems("Thing.make: (options: { read on: boolean }) -> ()"), [])

    def test_get_only_beside_set(self):
        self.assertTrue(problems("Session.getCurrent: () -> CurrentSession"))
        self.assertTrue(problems("Weapons.setSlots: (slots: { string }) -> ()", "Weapons.slots: () -> { string }"))
        self.assertEqual(problems("Weapons.getSlots: () -> { string }", api_text="setSlots: (slots) -> ()"), [])

    def test_deprecated_names_pass(self):
        self.assertEqual(problems("Voice.talk: (isTalking: boolean) -> ()", deprecated=("talk",)), [])
        self.assertEqual(problems("export type ToolInfo = {...}", deprecated=("ToolInfo",)), [])

    def test_the_api_passes(self):
        api = MODDING / "api"
        found = api_naming.problems_in(
            api_naming.read_lock(api / "surface.lock"),
            api_naming.deprecated_names(api),
            "\n".join(file.read_text(encoding="utf-8") for file in sorted(api.glob("*.d.luau"))),
        )
        self.assertEqual(found, [])


if __name__ == "__main__":
    unittest.main()
