# Poly Haven Importer

[Poly Haven](https://polyhaven.com) gives away 3D models for free. Every one of them is CC0, so you can put them in any mod. This tool brings them into a mod in one step.

For each model, it:

1. Asks the Poly Haven API about the model and its authors.
2. Downloads the glTF version with 1k textures to a temp folder.
3. Uses Blender to join it into one `.glb` file with the textures inside. The size stays the same, in meters. The origin moves to the center.
4. Saves it as `assets/models/<name>.glb` in your mod.
5. Adds the model to `assets/models.toml`.
6. Adds the asset name, authors, license, and link to `CREDITS.md`.

Running it again for the same name replaces that model. The other models stay as they are.

## What You Need

- Python 3.11 or newer.
- Blender. It was tested with Blender 5.3. The tool looks for it in `--blender`, then the `BLENDER` setting, then your `PATH`, then the usual install folders.

## Using It

Find a model on polyhaven.com. Its id is the last part of the page address: `polyhaven.com/a/barrel_03` has the id `barrel_03`.

Run this from the repository root:

```
python tools/polyhaven/import_polyhaven.py base/true barrel_03:name=oil_drum:collision=convex:mass=20 --blender "C:/Program Files/Blender Foundation/Blender 4.2/blender.exe"
```

The first argument is the mod folder. After it, list one or more models. Each model is its Poly Haven id, with settings after it, split by `:`.

| Setting | Means | If left out |
| --- | --- | --- |
| `name=` | The model's name in the game. Small letters, digits, and `_`. | The id in small letters |
| `collision=` | `box` for boxy things, `convex` for round things | `box` |
| `mass=` | Weight in kilograms | `10` |

Other options:

| Option | Means |
| --- | --- |
| `--blender PATH` | Where `blender.exe` is |
| `--download-folder PATH` | Where downloads go. They are never put in your mod. |

## Good to Know

- Ids are case sensitive. `Barrel_01` works, `barrel_01` does not.
- Most models are about 2 MB at 1k textures. Keep an eye on your mod's size.
- The tool moves each model's origin to the center of the model, like the base game's blocks and crates. To stand a model on the floor, spawn it half its height above the floor.
- `convex` wraps the whole model in one tight shell. It has no holes, so a chair's legs act like one solid block.
- Blender rebuilds some roughness and metal textures, and saves those as PNG. That makes a few files bigger. The tool does not ask Blender for JPEG instead, because Godot 4.7 can't load the JPEG files Blender writes.
- The `.glb` is a normal file. Open it in Blender if you want to change it.
