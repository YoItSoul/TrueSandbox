# Foundry

A one-storey warehouse with offices, a loading bay, and a yard, at dusk. Close quarters through doors and corridors, long sight lines across the yard.

A map built from its blueprint (`tools/proving_maps/specs/foundry.json`) in Blender with the shared textures and props of `true`, leak stains from ambientCG (CC0), and light baked with Cycles. The map itself carries only its shape, its light, its grime, and its sky: every surface is a `true/` texture, and every prop (cover, lamps, and the clutter, which can be knocked about) is a marker Base's `map_props` puts in. See `tools/proving_maps/README.md` to change or rebuild it.

- `assets/models/foundry.glb` is the whole map, and `foundry_lightmap.png` its baked light.
- `server/layout.luau` places it, hangs the doors, and tells game modes where everyone starts and which areas matter.
- `[sky]` in `mod.toml` sets the time of day.
