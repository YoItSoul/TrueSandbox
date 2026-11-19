"""Makes the window panes of the breakable_glass mod: clear glass, 1.2 meters tall, in the widths
the Proving Grounds maps use.

    blender --background --python make_glass_panes.py -- <breakable_glass mod folder>
"""

import pathlib
import sys

import bmesh
import bpy

sys.path.append(str(pathlib.Path(__file__).parent))

import model_kit  # noqa: E402

OUTPUT_FOLDER = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()

HEIGHT = 1.2
THICKNESS = 0.012
WIDTHS_CM = [100, 140, 150, 200, 250, 300, 400, 500, 800]
KILOGRAMS_PER_SQUARE_METER = 15.0


def glass_material():
    material = bpy.data.materials.new("glass")
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (0.62, 0.72, 0.76, 1.0)
    shader.inputs["Roughness"].default_value = 0.04
    shader.inputs["Alpha"].default_value = 0.22
    if hasattr(material, "surface_render_method"):
        material.surface_render_method = "BLENDED"
    if hasattr(material, "blend_method"):
        material.blend_method = "BLEND"
    return material


def pane(width, material):
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=1.0)
    bmesh.ops.scale(mesh, vec=(width, THICKNESS, HEIGHT), verts=mesh.verts)
    return model_kit.make_object(f"pane_{round(width * 100)}", mesh, material)


def main():
    model_kit.clear_scene()
    material = glass_material()
    made, entries = [], []
    for centimeters in WIDTHS_CM:
        width = centimeters / 100
        model = pane(width, material)
        made.append((model, (width, THICKNESS, HEIGHT)))
        mass = round(width * HEIGHT * KILOGRAMS_PER_SQUARE_METER, 1)
        entries.append(model_kit.manifest_entry(model.name, "box", mass, surface="glass"))
    model_kit.save_mod_assets(made, entries, OUTPUT_FOLDER, "glass_panes.blend")
    print(f"Made {len(made)} panes in {OUTPUT_FOLDER}")


main()
