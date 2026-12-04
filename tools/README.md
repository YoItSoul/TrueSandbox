# Tools

| Script | What it does |
| --- | --- |
| `build_definitions.sh` | Joins the files in `api/` into one definition file per realm, in `dist/api/` (or `build_definitions.sh <api folder> <output folder>`) |
| `check_api.sh` | Builds the definitions, checks every example mod (the site's examples too) in strict mode per realm, checks that their server code keeps game time, checks that realm mistakes are caught, compares the API with `api/surface.lock`, type-checks the code on the docs pages, tests those checks, and runs `doc_pictures.sh check` |
| `api_surface.py` | Reads the built definitions into the API's surface (`luau_definitions.py` does the reading): `save` writes `api/surface.lock`, `check` says what was removed, changed, or added since |
| `api_naming.py` | Checks every name in `api/surface.lock` against the rules on the docs' Naming page: camelCase members, PascalCase events and types, `Seconds` on times, `getX` only beside `setX`, `max` and `min` on limits, and no true/false as a plain argument. Deprecated names pass |
| `docs_code.py` | Type-checks every Luau code block on the docs pages, in its realm |
| `option_keys.py` | Checks the keys of every options table in base, the examples, and the docs' code against its type, since `luau-analyze` lets a wrong key through |
| `front_matter.mjs` | Checks that every docs page's front matter is YAML the site build reads, with a title, naming the file and line of any that isn't (needs `npm ci` in `site/`) |
| `doc_pictures.sh` | The pictures on the API pages: `check` fails if one is missing, out of date with its example, or not shown on a page; `types` type-checks the site's examples; `stale` lists the ones to make again. The engine repository's `tools/docs_screenshots.sh` makes them |
| `docs_assistant/` | The service behind the site's "Ask the docs" page: a local Gemma model answers from the docs, and each code block it writes is type-checked. See `docs_assistant/README.md` |

Run them from the repository root.

## Making Models With Blender

The base game's models are made by scripts in `tools/blender/`, run with Blender in the background. `model_kit.py` holds the shared parts: textures, box UVs in meters, `.glb` export, and the `models.toml` list.

| Script | Makes |
| --- | --- |
| `make_building_blocks.py` | `base/building_blocks` |
| `make_crates.py` | `base/crates` |
| `make_basic_weapons.py` | `base/basic_weapons` |
| `make_wine_bottles.py` | `base/true`'s four wine bottles, from Poly Haven's `wine_bottles_01` with the labels taken off |

`break_into_pieces.py` makes any model breakable: it cuts the model into chunks (the cut faces closed, hollow things kept hollow), saves them as one `<model>_pieces.glb` with no pictures of its own, and writes the pieces and the model's `health` into `models.toml`. Base's breakables addon does the rest.

```
blender --background --factory-startup --python tools/blender/break_into_pieces.py -- base/true clay_pot:7:health=3
```

```
blender --background --factory-startup --python tools/blender/make_crates.py -- base/crates
```

## Adding Models From Poly Haven

`tools/polyhaven/import_polyhaven.py` brings CC0 models from Poly Haven into a mod: it downloads them, turns each into one `.glb`, adds it to `models.toml`, and credits it in `CREDITS.md`. See `tools/polyhaven/README.md`. `tools/polyhaven/paint_out.py <mod>` paints writing off a mod's props from the list in its `source/painted_out.json` (see `base/true/README.md`).

## Maps From TrenchBroom and Hammer

`tools/trenchbroom/TrueSandbox` is the game setup for TrenchBroom. `list_shared_props.py` lists the `true` props in it, and `make_warehouse.py` writes the Warehouse's map. `vmf_to_map.py` turns a Hammer map (`.vmf`) into a map mod, with only Python 3.10 or newer: see the site's Bring over a Hammer map page.

```
python tools/trenchbroom/vmf_to_map.py C:/maps/my_map.vmf --out C:/mods
```

## The Luau Analyzer

The standard `luau-analyze` can't load definition files. `luau-analyze-definitions.patch` adds a `--definitions=<path>` option. It applies to Luau 0.746.

```
git clone https://github.com/luau-lang/luau
cd luau
git checkout 0.746
git apply /path/to/TrueSandbox/tools/luau-analyze-definitions.patch
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DLUAU_BUILD_TESTS=OFF
cmake --build build --target Luau.Analyze.CLI --config Release
```

Then run the check with `LUAU_ANALYZE=/path/to/luau/build/luau-analyze tools/check_api.sh`. It also needs Python 3.10 or newer (`python3` or `python`), with nothing to install.

## Editing the Definitions

| File | Holds |
| --- | --- |
| `api/types.d.luau` | Types used everywhere |
| `api/common.d.luau` | Services on every side: `Log`, `Timers`, `Storage`, `Mod` |
| `api/shared.d.luau` | Read-only services for `shared/` code |
| `api/server.d.luau` | Server-only types and services |
| `api/client.d.luau` | Client-only types and services |

- Types that mods need to name use `export type`.
- Fields a side must not change are marked `read`.
- A change that creates a new server or client boundary adds a test in `tests/realm_violations/`. Each test has a `.expected` file with text the error must contain, and an `.expected` file without its test fails the check.
- Comment `-- experimental` on a line to leave it out of the surface check. On the first line of a declaration, it leaves out the whole declaration.
- A line of `types.d.luau` or `common.d.luau` that ends in `-- client` is only on players' games: `build_definitions.sh` keeps it, without the mark, in the client's definitions and leaves it out of the server's and `shared/` code's. It's for a member of a shared type that only a player's game has, like `Player.shownName`.

## The API Surface

`api/surface.lock` is every declaration in the API, one per line, with the realms that have it: `server`, `client`, `shared`, two of them joined with `+`, or `all`. Types in `types.d.luau` and `common.d.luau` are in all three. A table's fields each get a line, so changing one field shows as that field:

```text
all           export type ModelFacts = {...}
all           read ModelFacts.name: string
client        Permissions.has: (player: Player, name: string | PermissionDescriptor) -> boolean
server        Permissions.has: (player: Player, name: string | PermissionDescriptor, target: Player?) -> boolean
server        function ServerEntity:destroy(): ()
```

The check fails when a line is gone from a realm that had it, and says so in plain words:

```text
These parts of the API were removed or changed:
Connection.disconnect was removed from players' games and shared code.
Timers.after changed.
    It was:  Timers.after: (seconds: number, callback: () -> ()) -> Connection
    Now:     Timers.after: (seconds: number, name: string, callback: () -> ()) -> Connection
```

It also fails when something new isn't in the lock yet, so new parts are guarded from the start. When a change can't break a mod (a new function, a new optional option), save the lock again with `ACCEPT_SURFACE=1 tools/check_api.sh` and commit it with the change. Anything else keeps its old form and gets an entry in `api/deprecated.toml`.

## Code on the Docs Pages

`check_api.sh` type-checks every ` ```lua ` and ` ```luau ` block on the site's pages, in strict mode, and reports mistakes at their line on the page. Words after the language say how to check a block; the site doesn't show them:

| Words | What they do |
| --- | --- |
| (none) | The block runs in the realms the nearest `<Realms />` above it lists, and is checked in each |
| `server`, `client`, `shared` | The realms to check it in, when they're not the section's |
| `title="server/x.luau"` | A file of a mod: checked in its folder's realm, and later blocks on the page can `require` it |
| `given="player: ServerPlayer, crate: ServerEntity"` | Names the block uses without making them, declared just before it |
| `error` | The block shows a mistake: it has to fail the check |
| `fragment` | Not whole code, like one field of a table: left out |

A page with no `<Realms />` names the realm on each block.

## Game Time

Gameplay goes by the game's clock, the physics tick, so the frame rate never changes what happens. `check_api.sh` fails on `os.clock()` in the `server` and `shared` code of the base mods and examples (the site's too), and on `Events.Update` in their `server` code: time those with `Timers.now()`, the game's clock, and server `Timers`. Players' games (`client`) can use both, for what they show. A line that really isn't gameplay, like timing your own code for the log, says why after `-- not gameplay:`:

```lua
local started = os.clock() -- not gameplay: how long loading the map took, for the log
```

Comments aren't looked at, so a comment can name `os.clock()`.

## Formatting

Luau files are formatted with StyLua: `stylua --check examples tests base`.

## Known Checker Behavior

- A frozen table literal is not accepted where a type with optional fields is expected unless the literal is annotated first: `table.freeze({ tags = { "crate" } } :: SpawnOptions)`. Types with only required fields, such as `Point2`, need no annotation.
- A subtype may redeclare a `read` field as writable. That is how `ServerPlayer.health` can be changed while `PlayerView.health` can't.
