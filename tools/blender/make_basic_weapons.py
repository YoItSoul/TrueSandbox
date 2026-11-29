import math
import pathlib
import sys

import bmesh
import mathutils

sys.path.append(str(pathlib.Path(__file__).parent))

import model_kit
from model_kit import box

OUTPUT_FOLDER = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()

TEXTURE_PIXELS = 32
GUN_METAL = (0.2, 0.2, 0.22)
STREAK = 0.035
METERS_PER_TILE = 0.25

PISTOL_PARTS = [
    ((0.03, 0.19, 0.035), (0.0, 0.06, 0.03)),
    ((0.028, 0.045, 0.11), (0.0, -0.005, -0.045)),
    ((0.026, 0.06, 0.012), (0.0, 0.04, -0.012)),
]

RIFLE_PARTS = [
    ((0.05, 0.42, 0.07), (0.0, 0.12, 0.02)),
    ((0.022, 0.38, 0.022), (0.0, 0.52, 0.035)),
    ((0.04, 0.05, 0.13), (0.0, 0.07, -0.08)),
    ((0.035, 0.04, 0.1), (0.0, -0.02, -0.06)),
    ((0.045, 0.24, 0.07), (0.0, -0.2, 0.0)),
    ((0.03, 0.12, 0.03), (0.0, 0.1, 0.075)),
]

CROWBAR_PARTS = [
    ((0.022, 0.62, 0.022), (0.0, 0.08, 0.0)),
    ((0.022, 0.03, 0.09), (0.0, 0.4, 0.034)),
    ((0.03, 0.06, 0.008), (0.0, -0.25, -0.006)),
]

GRENADE_PARTS = [
    ((0.058, 0.058, 0.08), (0.0, 0.0, 0.0)),
    ((0.03, 0.03, 0.022), (0.0, 0.0, 0.05)),
    ((0.012, 0.01, 0.075), (0.033, 0.0, 0.012)),
]

WEAPONS = [
    ("pistol_basic", PISTOL_PARTS, 0.9),
    ("rifle_basic", RIFLE_PARTS, 3.4),
    ("crowbar_basic", CROWBAR_PARTS, 1.5),
    ("grenade_basic", GRENADE_PARTS, 0.4),
]


PICTURE_LOOKS = {
    "picture_steel": ((0.34, 0.35, 0.37), 0.4, 0.6, 0.0),
    "picture_polymer": ((0.11, 0.11, 0.12), 0.8, 0.0, 0.0),
    "picture_sight": ((0.9, 0.55, 0.1), 0.5, 0.0, 0.0),
}

PISTOL_PICTURE = [
    box((0.03, 0.19, 0.035), (0.0, 0.06, 0.03), "picture_steel"),
    box((0.028, 0.045, 0.11), (0.0, -0.005, -0.045), "picture_polymer"),
    box((0.026, 0.06, 0.012), (0.0, 0.04, -0.012), "picture_polymer"),
    box((0.006, 0.008, 0.008), (0.0, 0.145, 0.051), "picture_sight"),
]

RIFLE_PICTURE = [
    box((0.05, 0.42, 0.07), (0.0, 0.12, 0.02), "picture_steel"),
    box((0.022, 0.38, 0.022), (0.0, 0.52, 0.035), "picture_steel"),
    box((0.04, 0.05, 0.13), (0.0, 0.07, -0.08), "picture_polymer"),
    box((0.035, 0.04, 0.1), (0.0, -0.02, -0.06), "picture_polymer"),
    box((0.045, 0.24, 0.07), (0.0, -0.2, 0.0), "picture_polymer"),
    box((0.03, 0.12, 0.03), (0.0, 0.1, 0.075), "picture_steel"),
    box((0.008, 0.01, 0.012), (0.0, 0.69, 0.052), "picture_sight"),
]

PICTURES = [
    ("pistol_basic_picture", PISTOL_PICTURE),
    ("rifle_basic_picture", RIFLE_PICTURE),
]


def brushed_metal(column, row):
    streak = STREAK * math.sin(row * 2.7 + math.sin(row * 0.9) * 3.0)
    speck = STREAK if (column * 7 + row * 13) % 29 == 0 else 0.0
    return tuple(channel + streak + speck for channel in GUN_METAL)


def build_mesh(parts):
    mesh = bmesh.new()
    for size, center in parts:
        matrix = mathutils.Matrix.Translation(center) @ mathutils.Matrix.Diagonal((*size, 1.0))
        bmesh.ops.create_cube(mesh, size=1.0, matrix=matrix)
    return mesh


def bounds_of(parts):
    lowest = [min(center[axis] - size[axis] / 2 for size, center in parts) for axis in range(3)]
    highest = [max(center[axis] + size[axis] / 2 for size, center in parts) for axis in range(3)]
    return tuple(high - low for low, high in zip(lowest, highest))


def main():
    model_kit.clear_scene()
    image = model_kit.make_image("gun_metal", TEXTURE_PIXELS, brushed_metal, OUTPUT_FOLDER / "source")
    material = model_kit.make_material("gun_metal", image, 0.45)
    made = []
    entries = []
    for name, parts, mass in WEAPONS:
        size = bounds_of(parts)
        mesh = build_mesh(parts)
        model_kit.box_map(mesh, size, METERS_PER_TILE)
        made.append((model_kit.make_object(name, mesh, material), size))
        entries.append(model_kit.manifest_entry(name, "box", mass, "metal"))
    looks = {name: model_kit.make_look(name, *look) for name, look in PICTURE_LOOKS.items()}
    for name, parts in PICTURES:
        made.append(model_kit.parts_model(name, parts, looks))
        entries.append(model_kit.manifest_entry(name, "box", 0.5, "metal"))
    model_kit.save_mod_assets(made, entries, OUTPUT_FOLDER, "basic_weapons.blend")
    print(f"Made {len(made)} weapon models and pictures in {OUTPUT_FOLDER}")


main()
