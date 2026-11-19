import pathlib
import sys

sys.path.append(str(pathlib.Path(__file__).parent))

import model_kit

OUTPUT_FOLDER = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()

TEXTURE_PIXELS = 512
METERS_PER_TILE = 1.0
GRID_STEP_METERS = 0.25
LINE_PIXELS = 3
METER_LINE_PIXELS = 6
BASE_GRAY = 0.55
LINE_GRAY = 0.38
METER_LINE_GRAY = 0.26
DENSITY_KG_PER_CUBIC_METER = 400.0
LIGHTEST_MASS_KG = 0.5

BOXES = [
    ("cube_25cm", (0.25, 0.25, 0.25)),
    ("cube_50cm", (0.5, 0.5, 0.5)),
    ("cube_75cm", (0.75, 0.75, 0.75)),
    ("cube_1m", (1.0, 1.0, 1.0)),
    ("cube_2m", (2.0, 2.0, 2.0)),
    ("cube_3m", (3.0, 3.0, 3.0)),
    ("plate_1x1m", (1.0, 1.0, 0.05)),
    ("plate_1x2m", (1.0, 2.0, 0.05)),
    ("plate_2x2m", (2.0, 2.0, 0.05)),
    ("plate_2x4m", (2.0, 4.0, 0.05)),
    ("plate_4x4m", (4.0, 4.0, 0.05)),
    ("beam_1m", (0.25, 0.25, 1.0)),
    ("beam_2m", (0.25, 0.25, 2.0)),
    ("beam_4m", (0.25, 0.25, 4.0)),
    ("wall_2x3m", (2.0, 0.1, 3.0)),
    ("wall_4x3m", (4.0, 0.1, 3.0)),
]

RAMPS = [
    ("ramp_1m", (1.0, 1.0, 1.0)),
    ("ramp_2x1m", (1.0, 2.0, 1.0)),
]


def line_shade(pixel):
    step_pixels = int(TEXTURE_PIXELS * GRID_STEP_METERS)
    if min(pixel, TEXTURE_PIXELS - pixel) < METER_LINE_PIXELS:
        return METER_LINE_GRAY
    step_position = pixel % step_pixels
    if min(step_position, step_pixels - step_position) < LINE_PIXELS:
        return LINE_GRAY
    return BASE_GRAY


def grid_color(column, row):
    shade = min(line_shade(column), line_shade(row))
    return (shade, shade, shade)


def mass_of(size, is_ramp):
    volume = size[0] * size[1] * size[2] * (0.5 if is_ramp else 1.0)
    return max(LIGHTEST_MASS_KG, round(volume * DENSITY_KG_PER_CUBIC_METER, 2))


def make_block(name, mesh, size, material, is_ramp):
    model_kit.box_map(mesh, size, METERS_PER_TILE)
    model = model_kit.make_object(name, mesh, material)
    entry = model_kit.manifest_entry(name, "convex" if is_ramp else "box", mass_of(size, is_ramp))
    return (model, size), entry


def main():
    model_kit.clear_scene()
    image = model_kit.make_image("block_grid", TEXTURE_PIXELS, grid_color, OUTPUT_FOLDER / "source")
    material = model_kit.make_material("block_grid", image, 0.85)
    made = []
    entries = []
    for name, size in BOXES:
        block, entry = make_block(name, model_kit.make_box_mesh(size), size, material, False)
        made.append(block)
        entries.append(entry)
    for name, size in RAMPS:
        block, entry = make_block(name, model_kit.make_ramp_mesh(size), size, material, True)
        made.append(block)
        entries.append(entry)
    model_kit.save_mod_assets(made, entries, OUTPUT_FOLDER, "building_blocks.blend")
    print(f"Made {len(made)} building blocks in {OUTPUT_FOLDER}")


main()
