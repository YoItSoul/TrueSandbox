# Building Blocks

Gray blocks in exact meter sizes. A grid line every 25 cm, and a darker line every meter, so pieces line up when you build.

| Kind | Models | Size |
| --- | --- | --- |
| Cubes | `cube_25cm`, `cube_50cm`, `cube_75cm`, `cube_1m`, `cube_2m`, `cube_3m` | Same on every side |
| Plates | `plate_1x1m`, `plate_1x2m`, `plate_2x2m`, `plate_2x4m`, `plate_4x4m` | 5 cm thick |
| Beams | `beam_1m`, `beam_2m`, `beam_4m` | 25 cm square |
| Walls | `wall_2x3m`, `wall_4x3m` | 10 cm thick, 3 m tall |
| Ramps | `ramp_1m`, `ramp_2x1m` | 1 m tall |

Every model weighs what its size says, at 400 kg per cubic meter, about the weight of light timber.

## Making Them Again

The blocks are made by a Blender script, so changing a size or adding a block is one line:

```
blender --background --factory-startup --python tools/blender/make_building_blocks.py -- base/building_blocks
```

It writes the models to `assets/models/`, the list to `assets/models.toml`, and `source/building_blocks.blend` with every block laid out in a row.
