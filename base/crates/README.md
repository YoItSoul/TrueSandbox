# Crates

Two wooden crates, built from boards like real ones: four slats on each side, held by a frame and a diagonal brace. The wood is the shared `true/plywood` texture.

| Model | Size | Weight | Health |
| --- | --- | --- | --- |
| `crate_small` | 50 cm | 5 kg | 35 |
| `crate_large` | 1 m | 20 kg | 70 |

Each breaks into twelve pieces of boards (`crate_small_piece_1` and on), two from each side, when Base's breakables addon breaks it.

Made by `tools/blender/make_crates.py`:

```
blender --background --factory-startup --python tools/blender/make_crates.py -- base/crates
```
