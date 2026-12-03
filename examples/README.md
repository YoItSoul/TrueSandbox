# Example Mods

Working mods that use the API. Each one is type-checked in strict mode for every realm by `tools/check_api.sh`, so the examples cannot drift from the definitions.

| Mod | Demonstrates |
| --- | --- |
| `health_hud` | Shared constants, a client `modules/` library, spatial player queries (a poison zone by Training Yard's pile of crates), timers, typed events, UI with live bindings (above Base's health card) |
| `crate_spawner` | Shared allowlist used by both realms, declared remote events, client input, server validation, entity spawning |
| `bodycam_look` | Look profiles, shader presets, material parameters, and handling entities that stream in after load |
| `weak_shelf` | Joints that break: a weld's `strength`, reading what it carries (`load`), and `Events.JointBroken`. Its `tests/` folder shows how to test a mod |
| `kept_things` | Saving things in the world (`Entities.save`), keeping the save in the server's `Database`, and bringing it back (`Entities.restore`) at `Events.SessionStarted` |
| `visit_book` | A server mod's own data as plain files the host opens: visits kept with its own SQL (`Sql.run`, values as `:name` places), a greeting the host writes in a text file (`Files.read`), and a CSV export for a spreadsheet (`Files.write`) |
| `safe_zone` | A zone (`Zones.add`) that heals the players in it, kept from its `entered` and `left` signals, and shared with players' games so a label says when you're inside |
| `hat_stand` | Attaching things (`entity:attachTo`): a crate hat on a character as it turns, and a solid lantern hanging off a post |
| `bench_seats` | Seats on any entity (`entity.seats`): two seats that sit and stand with the use key, exits in front, a character resting, and `seatTaken`/`seatFreed` |
| `price_board` | A screen in the world (`UI.screen`) worked with the crosshair and use, whose button asks the server, which checks the player and the rate before handing out a crate |
| `iso_camera_test` | A small game mode testing camera rigs (`Cameras.rig`): an orthographic isometric view turned in 90 degree steps, walking relative to the camera, click to walk (`Cameras.pick`, `player:walkTo`), a roof that hides when you go in, and a name (`UI.worldLabel`) and health bar (a billboard `UI.screen`) that face the camera |
| `magnet_tool` | A tool for Base's tool gun (`Tools.define` in `shared/`, `Tools.onUse` and `Tools.onRightUse` on the server): whip an object to pull the things near it in, right click to push them away, with Pull and Reach settings on its card in the tool menu |
| `dash_mode` | A movement mode with its own move in Luau (`Movement.defineMode` with `move`, `keys`, and `numbers`): tap G to dash along your look, predicted in the player's own game |
| `top_down_test` | A small game mode testing a top-down rig: walking relative to the camera, aiming at the mouse pointer or the right stick, shooting the basic pistol, and billboard health bars over targets |

To try one, copy its folder into your own mods folder (`%APPDATA%\TrueSandbox\mods` on Windows, `~/.local/share/TrueSandbox/mods` on Linux) and play Sandbox. The two camera tests are game modes of their own: pick them in the game mode list instead. They don't come with the game. New to modding? Start with the Your First Mod page on the modding site, which ends in a mod you can see in the game.

Each example follows the Mod Format page on the modding site. The base game mods in `base/` are worth reading too, for example `odd_weapons` for weapons with their own firing.
