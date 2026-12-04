# Meadow

A map: a grassy plain about 240 m across under a partly cloudy sky. The middle is flat to start in. Around it are two hills and a hollow with gentle slopes, and three bumps to ramp off, and the ground rises into hills all round toward the horizon.

## For modders

- Players start on a 10 by 10 m pad of light concrete in the middle, scored with a grid a meter square and edged with a smooth border. It's a model of its own (`spawn_pad`, surface `"concrete"`, made by `source/make_spawn_pad.py`), and the ground has a hole under it, so no grass grows there.
- The four free spawn spots (the ones Sandbox uses) are on the pad, facing north toward the biggest bump, 2 m tall and about 30 m away. Team spawn spots line the south (Blue) and north (Red) edges of the middle. It posts them on `map:spawns`, and the middle on `map:zones`.
- The ground is one model with exact collision, so things roll down the slopes. Its `surface` is `"grass"`.
- Grass grows on it from `[[foliage]]` in `mod.toml`: `grass_tuft`, made by `source/make_grass_tuft.py`, six to a square meter wherever the ground is no steeper than 30 degrees. Each player's game places the tufts itself from the seed.
- It's made by a script, not by hand: `source/make_meadow.py` builds the heights, the grid (every meter in the middle, wider apart further out), and the vertex colors, and packs the ground textures into `assets/models/meadow.glb`. Change the hills or bumps there and run it again, with the textures' folder (see CREDITS.md).

## Files

- `server/layout.luau`: places the ground and the pad, and posts the spawn spots and the middle zone.
- `source/make_meadow.py`: makes `assets/models/meadow.glb`.
- `source/make_spawn_pad.py`: makes `assets/models/spawn_pad.glb`, from the True mod's concrete.
