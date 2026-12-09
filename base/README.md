# Base Game

The base game of True Sandbox, built as mods on the public API. Nothing here uses anything modders can't.

Each folder is one mod, with the same layout as any other mod. See the Mod Format page on the modding website.

To change what one does, don't edit it here (these folders are replaced when the game updates), and don't copy it. Make a mod of your own: **Make a new mod** in the game's **Mods** window (pause menu or main menu) starts one in your own mods folder, and it reloads when you save a script. Your mod talks to these the way they talk to each other, through messages, tags, values, and names; each mod's README lists what it listens for, and so does the How the Base Mods Talk to Each Other page on the modding website. To play a different version of an addon, make a game mode built on the one you play that leaves the addon out (`excludes`) and includes yours. See the Change a Mod page on the modding website.

| Mod | What it adds |
| --- | --- |
| `building_blocks` | Gray grid blocks in exact meter sizes: cubes, plates, beams, walls, and ramps |
| `crates` | Wooden crates built from boards, which break into them: `crate_small` and `crate_large` |
| `true` | The shared materials and props every map and mod can use, like Half-Life 2's in Source (Poly Haven, CC0). Loads in every game mode. |
| `basic_weapons` | A placeholder pistol and rifle, for testing and to learn from |
| `odd_weapons` | A shotgun, a grenade launcher, a rocket launcher, a bomb marker, a gravity gun, a lightning gun that chains between targets, and a crossbow, made with fire hooks, projectiles, and explosion presets |
| `people` | Civilians and suspects who notice you, give up, run, or fight back fairly |
| `soldiers` | Friendly soldiers who follow you, and enemy soldiers who assault, flank, sneak up, or pin you down from cover |
| `zombies` | Walkers that shamble and scratch, and runners that sprint and bite, on the Universal Animation Library's zombie clips |
| `drill_house` | Map: a one-floor house of small rooms with doors between them, drawn from a seed |
| `stun_grenade` | A thrown flash and bang that blinds and stuns but hurts nobody |
| `less_lethal` | A beanbag shotgun that hurts a little and stuns |
| `doors` | Doors that swing open, lock, and break when shot or blown in (the use key opens and closes them) |
| `drones` | Hostile military drones in five kinds, armored and armed with miniguns |
| `vehicles` | Vehicles to get in and drive |
| `vehicle_damage` | Addon: wheels shot flat, parts shot off, vehicles that blow up into wrecks, and the tool gun's Repair tool (Sandbox) |
| `toys` | Things to play with, like a soft rubber ball |
| `impacts` | Bullet holes with depth, muzzle flashes, and ejected casings, used by every gun |
| `breakable_glass` | Window panes that shatter when shot; the Foundry and Route 9 Motel maps glaze their windows with them |
| `explosions` | The explosion effects: `explosion_frag`, `explosion_rocket`, and `explosion_bomb` |
| `hand` | The hand: picks things up, freezes, turns, pulls in, and shoves away. Adds Freeze and Unfreeze to the interaction menu |
| `carry` | Plain hands: pick up loose things and drag bodies. Traitor's instead of the hand |
| `tools` | The tool gun: welds, ropes, hinges, balloons, thrusters, paint, and remove |
| `training_yard` | Map: a 32 by 32 meter test area with ramps, steps, crates, and props |
| `skate_park` | Map: a concrete lot with a half-pipe, a bowl, a fun box, and a rail, built in Blender as one model |
| `meadow` | Map: a grassy plain with gentle hills, a hollow, and bumps to ramp off, under a cloudy sky, made by a script |
| `traitor_warehouse` | Map: two halls joined by a door, with lamps, crates, team spawns, and a zone, made in TrenchBroom |
| `traitor_foundry` | Map: a one-storey warehouse with offices, a loading bay, and a yard, at dusk |
| `traitor_route9_motel` | Map: a roadside motel, diner, and fuel stop at night |
| `sandbox` | Game mode (13+): play freely, with a spawn menu on Q |
| `weapon_light` | Addon: L switches the light on your gun, and everyone sees it |
| `weapon_slots` | Addon: a thin row of numbered slots along the top, naming the weapon in your hands, for a few seconds when you switch |
| `map_props` | Addon: puts in the props a map places with `prop` markers, on every map |
| `breakables` | Addon: props with health break into pieces when shot, blown up, or dropped hard, with the sound of their material breaking; the pieces fade away |
| `fall_damage` | Addon: landing hard hurts, for game modes that want it |
| `teams` | Addon: even teams when a game mode asks for them, with team chat (Y), team spawns, and friendly fire off |
| `voice` | Addon: hold V to talk, who's talking on screen, and mute anyone's voice from the scoreboard |
| `sharing` | Addon: your things are yours; others can't grab, tool, or remove them unless you share them from the scoreboard |
| `admin` | Addon: the host can kick or ban players from the scoreboard's menu; a ban picks its reason from a short list |
| `use_prompt` | Addon: corners close round the crosshair when you look at something usable |
| `spawn_menu` | Addon: hold Q to spawn props, weapons, and tools |
| `interaction_menu` | Addon: hold G on something to see what you can do with it, like Freeze; any mod can add to the list (Sandbox) |
| `context_menu` | Addon: tap C for a pointer, select several things, and right click to do the same to all of them, from the same list as G (Sandbox) |
| `settings` | Addon: a settings window with every key in the game |
| `main_menu` | Menu: pick a game mode and a map that fits it, then play |
| `inspector` | `inspector` in the console: what you're looking at, which mod made it, and its joints; `inspector_mod` opens that mod in the Mods window |
| `pose_viewer` | `pose_viewer` in the console: stand any rigged model in front of you and pose it |
| `weapon_lab` | `weapon_lab` in the console: line up a gun live and copy the numbers |
| `profiler` | `profiler` in the console: frames per second, engine time, and each mod's script time |

The console itself isn't a mod: it's the game's own, like the settings, Mods, and report windows, so no mod or server can remove it, cover it, or keep it from opening (decision 0029). The key under Escape (`), or both sticks pressed in on a controller, opens it anywhere; it shows the log, runs `leave`, `quit`, `report`, `settings`, `mods`, `help`, and every mod's commands, and runs Luau on your game or, in a game you run, its server. Mods add commands with `Console.command`.

Every model here goes through the same `assets/models.toml` a modder's mod uses. The engine's only model of its own is a temporary player capsule, until the player character arrives.

Content mods load in every game. Maps, game modes, and menus load only when picked. See "Kinds of mods" on the Mod Format page.

Coming next: a base game mode that other game modes build on.
