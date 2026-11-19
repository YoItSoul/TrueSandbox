"""Builds Traitor's ammo box.

Run with Blender in the background:

    blender --background --python tools/blender/make_ammo_box.py -- base/traitor/assets/models/ammo_box.glb

An olive metal can with a hinged lid, a latch on the front, and a
folding handle on top. No markings: it reads as ammo from its shape.
The origin sits on the bottom, in the middle.
"""

import sys

import bmesh
import bpy

LENGTH = 0.30
WIDTH = 0.14
HEIGHT = 0.19
LID = 0.035
LIP = 0.006


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def material(name, color, metallic, roughness):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return made


def box(name, size, at, bevel, painted):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    made = bpy.context.active_object
    made.name = name
    made.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        modifier = made.modifiers.new("bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        bpy.ops.object.modifier_apply(modifier="bevel")
    made.data.materials.append(painted)
    return made


def handle(painted):
    # A flat strap bent into a U, lying folded on the lid.
    mesh = bpy.data.meshes.new("handle")
    built = bmesh.new()
    half = 0.075
    rise = 0.022
    strap = 0.012
    thick = 0.004
    top = HEIGHT + 0.002
    path = [(-half, top), (-half, top + rise), (half, top + rise), (half, top)]
    rings = []
    for x, z in path:
        ring = [
            built.verts.new((x - thick, -strap, z)),
            built.verts.new((x - thick, strap, z)),
            built.verts.new((x + thick, strap, z)),
            built.verts.new((x + thick, -strap, z)),
        ]
        rings.append(ring)
    for first, second in zip(rings, rings[1:]):
        for side in range(4):
            built.faces.new((first[side], first[(side + 1) % 4], second[(side + 1) % 4], second[side]))
    built.to_mesh(mesh)
    built.free()
    made = bpy.data.objects.new("handle", mesh)
    bpy.context.collection.objects.link(made)
    made.data.materials.append(painted)
    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    olive = material("ammo_box_paint", (0.17, 0.19, 0.09, 1.0), 0.35, 0.55)
    steel = material("ammo_box_steel", (0.32, 0.32, 0.3, 1.0), 0.9, 0.4)
    body_height = HEIGHT - LID
    parts = [
        box("body", (LENGTH, WIDTH, body_height), (0, 0, body_height / 2), 0.006, olive),
        box("lid", (LENGTH + LIP * 2, WIDTH + LIP * 2, LID), (0, 0, body_height + LID / 2), 0.008, olive),
        # Ribs pressed into the long sides.
        box("rib_front", (LENGTH * 0.8, 0.006, 0.012), (0, -WIDTH / 2 - 0.002, body_height * 0.35), 0.002, olive),
        box("rib_back", (LENGTH * 0.8, 0.006, 0.012), (0, WIDTH / 2 + 0.002, body_height * 0.35), 0.002, olive),
        # The latch on the short end, and the hinge along the back.
        box("latch", (0.012, 0.05, 0.06), (LENGTH / 2 + 0.008, 0, body_height - 0.012), 0.003, steel),
        box("hinge", (LENGTH * 0.9, 0.012, 0.012), (0, WIDTH / 2 + LIP + 0.003, body_height), 0.004, steel),
        handle(steel),
    ]
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = "ammo_box"
    bpy.ops.object.shade_auto_smooth(angle=0.6)
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
