# Proving Grounds maps

The maps that ship with Proving Grounds (Foundry and Route 9 Motel) are built from blueprints, so a layout change is an edit to a JSON file and one command.

| File | What it is |
| --- | --- |
| `specs/<map>.json` | The blueprint in meters: rooms, walls, doors, windows, cover, light fixtures, the sun or moon, and where every kind of match spawns. |
| `specs/textures.json` | Which shared texture (`base/true`) covers each surface of each map, and how big one picture is in meters. |
| `specs/props.json`, `specs/fixtures.json` | Which shared prop (`base/true`) stands in for each kind of cover and light fixture. |
| `specs/dressing.json` | Everyday clutter for each style of room: which shared props, how much of the walls to fill, which come in groups or stacks. |
| `blueprint.py` | Turns a blueprint into boxes, markers, and fixtures. Plain Python. |
| `specs/grime.json` | Leak stains (ambientCG, CC0) down the walls, dirt along the walls' feet, and oil stains: how many, how big, how dark, and where. |
| `grime.py`, `floor_grime.py`, `grime_pictures.py`, `blender_grime.py` | Pick where leaks hang (from the tops of walls, never over a hole) and where floors get dirty, make the dirt and oil pictures, and draw it all with the `grime` look. |
| `specs/markings.json`, `blender_markings.py` | Paint on the ground (parking stalls, curb lines): worn, cut-out lines baked with the map. |
| `retint_grime.py` | Makes a built map's grime lighter or darker without rebuilding it (grime isn't baked). |
| `dressing.py` | Picks where the clutter goes, along walls and clear of doors, windows, cover, and spawns. Plain Python. |
| `fetch_textures.py` | Checks `base/true` has every texture and prop the specs name, and downloads the leak stains into `.download_cache/` and the skies into the map mods. |
| `build_in_blender.py` | Builds the map in Blender, bakes its light with Cycles, and exports it into `base/<map>/assets/models/`. |

## Rebuilding a map

```
python fetch_textures.py
blender --background --python build_in_blender.py -- foundry
```

It takes a few minutes on a graphics card. Add `--save-blend some/folder/foundry.blend` to keep the scene, `--no-bake` to skip the bake while trying layout changes, and `--size` or `--samples` for a sharper or quicker lightmap.

## How a blueprint becomes a map

- **Shared content**: every surface is a texture from `base/true`, and the exported materials are named `true/<texture>` with no pictures, so the game uses the shared ones. Cover, lamps, and clutter are `true` props: the export holds a `prop` marker for each, and Base's `map_props` puts them in. A map comes to well under a megabyte, plus its lightmap and sky.
- **Walls** follow every room edge. Edges on a building's outline are 0.3 m exterior walls with the outside texture facing out; the rest are 0.15 m interior walls. Doors, windows, and openings cut holes in them.
- **Light fixtures** become Blender lights: tubes and high bays as area lights, lamps as points, beams as spots. Their light is baked. Fixtures marked `flicker` stay real lights in the game (marked `live`), and ones marked `off` are left out.
- **The sun or moon** is the game's own, set by `[sky]` in the map's `mod.toml`, so it casts moving shadows. The bake uses the sky's color for the light coming through windows and doors.
- **Markers** are Blender empties with a `kind` property: spawn points (with a `set` for each kind of match, and a `team`), doors, and zones (a Cube empty whose box is the zone). The map's `server/layout.luau` reads them with `Maps.points`.
- **Clutter** stands against the walls of each room with a style (`rooms` in `specs/dressing.json`) and along the outside of the buildings. It never goes in a doorway or a door's swing, in front of a window it would block, on cover, or on a spawn point, so it doesn't change the lines of sight the blueprint drew. The same map always gets the same clutter. Clutter comes in loose, so it can be knocked about, and stays out of the bake.
- **Grime**: leak stains hang from the tops of the outside walls and inside some rooms, dirt gathers along the foot of every inside wall, and oil stains lie in garages and beside parked cars, all as planes with the `grime` look: the game multiplies the wall by them, so they darken it in light and shadow without being baked.
- **The lightmap** is high range (`lightmap_range = 8` in `models.toml`), so bright lamps don't clip.

Spawn sets: `teams`, `free_for_all`, `hold`, `pairs`, `elimination`, and `plant`. Each game mode asks the rounds addon for its own with `spawnSet`.
