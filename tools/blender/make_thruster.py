"""Builds the tool gun's thruster model.

Run with Blender in the background:

    blender --background --python tools/blender/make_thruster.py -- base/tools/assets/models/thruster.glb

A short dark metal can with a flared nozzle and a glowing orange ring
inside it. Its base sits at the origin and the nozzle points up, so in
the game it points along +Y: the tools mod turns +Y to face away from
the surface it's stuck on.
"""

import sys

import bpy

BASE_RADIUS = 0.07
BASE_HEIGHT = 0.02
BODY_RADIUS = 0.055
BODY_HEIGHT = 0.12
NOZZLE_NARROW = 0.04
NOZZLE_WIDE = 0.065
NOZZLE_HEIGHT = 0.06
RING_THICKNESS = 0.008


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def material(name, color, metallic, roughness, glow=None):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if glow:
        shader.inputs["Emission Color"].default_value = glow
        shader.inputs["Emission Strength"].default_value = 5.0
    return made


def cylinder(radius, depth, bottom, metal):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth, location=(0, 0, bottom + depth / 2))
    made = bpy.context.active_object
    made.data.materials.append(metal)
    return made


def nozzle(bottom, metal):
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=NOZZLE_NARROW, radius2=NOZZLE_WIDE, depth=NOZZLE_HEIGHT,
                                    location=(0, 0, bottom + NOZZLE_HEIGHT / 2), end_fill_type="NOTHING")
    made = bpy.context.active_object
    made.data.materials.append(metal)
    return made


def glow_ring(height, glow):
    bpy.ops.mesh.primitive_torus_add(major_radius=NOZZLE_NARROW, minor_radius=RING_THICKNESS, major_segments=32,
                                     minor_segments=8, location=(0, 0, height))
    made = bpy.context.active_object
    made.data.materials.append(glow)
    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    metal = material("thruster_metal", (0.16, 0.17, 0.19, 1.0), 0.9, 0.35)
    glow = material("thruster_glow", (1.0, 0.5, 0.15, 1.0), 0.0, 0.4, (1.0, 0.5, 0.15, 1.0))
    top_of_body = BASE_HEIGHT + BODY_HEIGHT
    parts = [
        cylinder(BASE_RADIUS, BASE_HEIGHT, 0.0, metal),
        cylinder(BODY_RADIUS, BODY_HEIGHT, BASE_HEIGHT, metal),
        nozzle(top_of_body, metal),
        glow_ring(top_of_body + RING_THICKNESS, glow),
    ]
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.shade_smooth()
    bpy.ops.object.join()
    parts[0].name = "thruster"
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
