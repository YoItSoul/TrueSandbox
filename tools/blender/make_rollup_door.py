"""Makes the doors mod's roll-up door: a 4 by 3.5 meter steel shutter, with Poly Haven's
painted_metal_shutter photo texture (CC0).

    blender --background --python make_rollup_door.py -- <doors mod folder> <folder with the texture>

The texture folder needs painted_metal_shutter_diff_2k.jpg, _nor_gl_2k.jpg, and _arm_2k.jpg
(tools/proving_maps/fetch_textures.py downloads them into its .download_cache).
"""

import pathlib
import sys

import bmesh
import bpy

sys.path.append(str(pathlib.Path(__file__).parent))

import model_kit  # noqa: E402

arguments = sys.argv[sys.argv.index("--") + 1:]
OUTPUT_FOLDER = pathlib.Path(arguments[0]).resolve()
TEXTURES = pathlib.Path(arguments[1]).resolve()

WIDTH, HEIGHT, THICKNESS = 4.0, 3.5, 0.08
METERS_PER_TILE = 2.0
MASS = 180.0


def shutter_material():
    material = bpy.data.materials.new("shutter")
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    color = nodes.new("ShaderNodeTexImage")
    color.image = bpy.data.images.load(str(TEXTURES / "painted_metal_shutter_diff_2k.jpg"))
    links.new(color.outputs["Color"], shader.inputs["Base Color"])
    bumps = nodes.new("ShaderNodeTexImage")
    bumps.image = bpy.data.images.load(str(TEXTURES / "painted_metal_shutter_nor_gl_2k.jpg"))
    bumps.image.colorspace_settings.name = "Non-Color"
    normal = nodes.new("ShaderNodeNormalMap")
    links.new(bumps.outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    packed = nodes.new("ShaderNodeTexImage")
    packed.image = bpy.data.images.load(str(TEXTURES / "painted_metal_shutter_arm_2k.jpg"))
    packed.image.colorspace_settings.name = "Non-Color"
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(packed.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], shader.inputs["Roughness"])
    links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    return material


def main():
    model_kit.clear_scene()
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=1.0)
    bmesh.ops.scale(mesh, vec=(WIDTH, THICKNESS, HEIGHT), verts=mesh.verts)
    model_kit.box_map(mesh, (WIDTH, THICKNESS, HEIGHT), METERS_PER_TILE)
    model = model_kit.make_object("rollup_door", mesh, shutter_material())
    entry = model_kit.manifest_entry("rollup_door", "box", MASS, surface="metal")
    models = OUTPUT_FOLDER / "assets" / "models"
    model_kit.export_glb(model, models)
    listing = OUTPUT_FOLDER / "assets" / "models.toml"
    text = listing.read_text(encoding="utf-8")
    if 'name = "rollup_door"' not in text:
        listing.write_text(text.rstrip("\n") + "\n\n" + entry, encoding="utf-8", newline="\n")
    print(f"Made the roll-up door in {models}")


main()
