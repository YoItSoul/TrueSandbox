# Building Blocks

Gray blocks in exact meter sizes, with a grid line every 25 cm and a darker line every meter, so pieces line up when you build.

## For modders

- Cubes, the same on every side: `cube_25cm`, `cube_50cm`, `cube_75cm`, `cube_1m`, `cube_2m`, `cube_3m`.
- Plates, 5 cm thick: `plate_1x1m`, `plate_1x2m`, `plate_2x2m`, `plate_2x4m`, `plate_4x4m`.
- Beams, 25 cm square: `beam_1m`, `beam_2m`, `beam_4m`.
- Walls, 10 cm thick, 3 m tall: `wall_2x3m`, `wall_4x3m`.
- Ramps, 1 m tall: `ramp_1m`, `ramp_2x1m`.
- Every model weighs what its size says, at 400 kg per cubic meter, about the weight of light timber.
- The blocks are made by a Blender script, so changing a size or adding a block is one line. It writes the models to `assets/models/`, the list to `assets/models.toml`, and `source/building_blocks.blend` with every block laid out in a row:

  ```
  blender --background --factory-startup --python tools/blender/make_building_blocks.py -- base/building_blocks
  ```
