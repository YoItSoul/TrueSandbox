# Route 9 Motel

A roadside motel, diner, and fuel stop at night. Rooms off a covered walkway, a parking lot in the open, and a lit canopy over the pumps.

## For modders

- A map built from its blueprint (`tools/proving_maps/specs/route9_motel.json`) in Blender with the shared textures and props of `true`, leak stains from ambientCG (CC0), and light baked with Cycles.
- The map itself carries only its shape, its light, its grime, and its sky: every surface is a `true/` texture, and every prop (cover, lamps, and the clutter, which can be knocked about) is a marker Base's `map_props` puts in.
- See `tools/proving_maps/README.md` to change or rebuild it.
- `[sky]` in `mod.toml` sets the time of day.

## Files

- `assets/models/route9_motel.glb`: the whole map, and `route9_motel_lightmap.png` its baked light.
- `server/layout.luau`: places it, hangs the doors, and tells game modes where everyone starts and which areas matter.

## Credits

- Leak stains: ambientCG, CC0.
