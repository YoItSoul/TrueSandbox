# Skate Park

A map: a 40 by 40 meter concrete lot with a half-pipe, a raised bowl with a ramp up to its deck, a fun box with ramps on both ends, and a rail. Crates, a drum, and a tyre to roll around.

## For modders

It shows how to make a map in Blender instead of out of building blocks (see [Make a map in Blender](https://truedocs.studioblack.dev/start/maps-blender/)):

1. Model the whole map in Blender. `tools/blender/make_skate_park.py` builds this one from code, but you can model by hand.
2. Export it as a `.glb` into `assets/models/`.
3. List it in `assets/models.toml` with `collision = "exact"`, so collision follows every curve of the mesh.
4. Spawn it once from `server/layout.luau`, frozen and tagged `map`.

- Exact collision only works for things that never move, so the game refuses to spawn an exact model unless it's frozen.
- It needs the `crates` and `true` mods for its loose things. They are content mods, so they load in every game.
- Don't edit this folder (it's replaced when the game updates), and don't copy it. Make a park of your own instead: press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), add `kind = "map"` to its `mod.toml`, and follow the steps above. `tools/blender/make_skate_park.py` is a good start; give your model a name of its own. A script you save reloads right away.
- Your map has its own id, so it shows next to Skate Park in the main menu's map list.
- To work in other game modes the way this one does, post `map:spawns` from a server script, like `server/spawns.luau`: Base brings players back at those points, at their team's when there are teams.
- Say what it has in `mod.toml`, like this map's `offers = ["spawns", "team_spawns", "zones"]`, so game modes that need those run on it.

## Files

- `server/layout.luau`: spawns the map once, frozen and tagged `map`.
- `server/spawns.luau`: posts `map:spawns`.
- `tools/blender/make_skate_park.py`: builds the model from code.
