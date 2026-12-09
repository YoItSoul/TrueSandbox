# Foundry

A one-storey warehouse with offices, a loading bay, and a yard, at dusk. Close quarters through doors and corridors, long sight lines across the yard.

## For modders

- Built from its blueprint (`tools/proving_maps/specs/foundry.json`) in Blender with the shared textures and props of `true`, and light baked with Cycles. See `tools/proving_maps/README.md` to change or rebuild it, and [Maps from Blender](https://truedocs.studioblack.dev/start/maps-blender/).
- The map itself carries only its shape, its light, its grime, and its sky: every surface is a `true/` texture, and every prop (cover, lamps, and the clutter, which can be knocked about) is a marker Base's `map_props` puts in.
- It tells game modes where everyone starts and which areas matter with `map:spawns`, `map:zones`, and `map:barricades` (lines a mode can close off). Each spawn point belongs to one set (`teams`, `free_for_all`, `hold`, `pairs`, `elimination`, `plant`), so each game mode can pick the set it wants. See [How the base mods talk to each other](https://truedocs.studioblack.dev/start/base-mod-contracts/).
- `[sky]` in `mod.toml` sets the time of day.

## Files

- `assets/models/foundry.glb`: the whole map, and `foundry_lightmap.png` its baked light.
- `server/layout.luau`: places it, hangs the doors, and tells game modes where everyone starts and which areas matter.
- `mod.toml`: the `[sky]` settings.

## Credits

- Leak stains from ambientCG (CC0).
