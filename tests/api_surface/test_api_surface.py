import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from collections.abc import Callable
from pathlib import Path

MODDING = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(MODDING / "tools"))

import api_surface

BASH = shutil.which("bash")


def copied_api(folder: str) -> Path:
    return Path(shutil.copytree(MODDING / "api", Path(folder) / "api"))


def built_surface(api_folder: Path) -> api_surface.Surface:
    definitions = api_folder.parent / "definitions"
    build = [BASH, (MODDING / "tools" / "build_definitions.sh").as_posix(), api_folder.as_posix(), definitions.as_posix()]
    subprocess.run(build, check=True, capture_output=True)
    return api_surface.surface_of(definitions)


def replace_once(file: Path, old: str, new: str) -> None:
    text = file.read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise AssertionError(f"{file.name} should hold this text once, to change it:\n{old}")
    file.write_text(text.replace(old, new), encoding="utf-8")


def move_block(source: Path, header: str, destination: Path) -> None:
    text = source.read_text(encoding="utf-8")
    block = re.search(rf"^{re.escape(header)}\n.*?^\}}\n", text, flags=re.MULTILINE | re.DOTALL)
    if block is None:
        raise AssertionError(f"{source.name} has no block starting with: {header}")
    source.write_text(text.replace(block.group(), ""), encoding="utf-8")
    destination.write_text(block.group() + destination.read_text(encoding="utf-8"), encoding="utf-8")


class SurfaceCheckTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        if BASH is None:
            raise RuntimeError("bash is needed to build the definitions")
        with tempfile.TemporaryDirectory() as folder:
            cls.locked = built_surface(copied_api(folder))

    def report_after(self, change: Callable[[Path], None]) -> str:
        with tempfile.TemporaryDirectory() as folder:
            api = copied_api(folder)
            change(api)
            return "\n".join(api_surface.report(self.locked, built_surface(api)))

    def test_nothing_changed_reports_nothing(self) -> None:
        self.assertEqual(self.report_after(lambda api: None), "")

    def test_a_removed_field_is_caught_when_other_types_have_the_same_line(self) -> None:
        def remove_name(api: Path) -> None:
            types = api / "types.d.luau"
            replace_once(types, "export type HoldDescriptor = {\n    read name: string,\n", "export type HoldDescriptor = {\n")
            self.assertIn("    read name: string,\n", types.read_text(encoding="utf-8"))

        self.assertIn("HoldDescriptor.name was removed.", self.report_after(remove_name))

    def test_a_function_moved_from_every_realm_to_the_server_is_caught_on_the_others(self) -> None:
        def move_connection(api: Path) -> None:
            move_block(api / "types.d.luau", "export type Connection = {", api / "server.d.luau")

        report = self.report_after(move_connection)
        self.assertIn("Connection.disconnect was removed from players' games and shared code.", report)

    def test_a_changed_signature_says_what_it_was_and_is(self) -> None:
        def add_timer_name(api: Path) -> None:
            replace_once(api / "common.d.luau", "after: (seconds: number,", "after: (seconds: number, name: string,")

        report = self.report_after(add_timer_name)
        self.assertIn("Timers.after changed.\n", report)
        self.assertIn("    It was:  Timers.after: (seconds: number, callback: () -> ()) -> Connection\n", report)
        self.assertIn("    Now:     Timers.after: (seconds: number, name: string, callback: () -> ()) -> Connection\n", report)

    def test_a_field_made_read_only_is_a_change(self) -> None:
        def freeze_forward(api: Path) -> None:
            replace_once(api / "types.d.luau", "    forward: number,\n    right: number,", "    read forward: number,\n    right: number,")

        self.assertIn("MoveInput.forward changed.", self.report_after(freeze_forward))

    def test_experimental_parts_can_change_freely(self) -> None:
        def drop_console_run_realm(api: Path) -> None:
            replace_once(api / "client.d.luau", "run: (code: string, realm: Realm?) -> (),", "run: (code: string) -> (),")

        self.assertEqual(self.report_after(drop_console_run_realm), "")

    def test_new_parts_must_be_added_to_the_lock(self) -> None:
        def add_timer(api: Path) -> None:
            replace_once(api / "common.d.luau", "declare Timers: {\n", "declare Timers: {\n    soon: (callback: () -> ()) -> Connection,\n")

        report = self.report_after(add_timer)
        self.assertIn("    all Timers.soon: (callback: () -> ()) -> Connection\n", report)
        self.assertNotIn("removed or changed", report)

    def test_the_lock_reads_back_as_it_was_saved(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            lock = Path(folder) / "surface.lock"
            lock.write_text(api_surface.lock_text(self.locked), encoding="utf-8")
            self.assertEqual(api_surface.read_lock(lock), self.locked)


if __name__ == "__main__":
    unittest.main()
