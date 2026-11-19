"""Builds the tool gun's balloon model.

Run with Blender in the background:

    blender --background --python tools/blender/make_balloon.py -- base/tools/assets/models/balloon.glb

The balloon is white so the tool gun's paint can tint it any color.
"""

import sys

import bpy

BALLOON_RADIUS = 0.3
BALLOON_STRETCH = 1.2
KNOT_RADIUS = 0.04
KNOT_DEPTH = 0.07


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def rubber():
    material = bpy.data.materials.new("balloon_rubber")
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (0.92, 0.92, 0.92, 1.0)
    shader.inputs["Roughness"].default_value = 0.25
    return material


def add_body(material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=BALLOON_RADIUS)
    body = bpy.context.active_object
    body.scale = (1.0, 1.0, BALLOON_STRETCH)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_smooth()
    body.data.materials.append(material)
    return body


def add_knot(material):
    bottom = -BALLOON_RADIUS * BALLOON_STRETCH
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=KNOT_RADIUS, radius2=0.0, depth=KNOT_DEPTH,
                                    location=(0.0, 0.0, bottom - KNOT_DEPTH * 0.3))
    knot = bpy.context.active_object
    knot.data.materials.append(material)
    return knot


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = rubber()
    body = add_body(material)
    knot = add_knot(material)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    knot.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "balloon"
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
