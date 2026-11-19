"""Builds the tool gun's hoverball model.

Run with Blender in the background:

    blender --background --python tools/blender/make_hoverball.py -- base/tools/assets/models/hoverball.glb

A dark metal ball with a glowing blue band around its middle.
"""

import sys

import bpy

BALL_RADIUS = 0.15
BAND_RADIUS = 0.152
BAND_THICKNESS = 0.02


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
        shader.inputs["Emission Strength"].default_value = 4.0
    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=BALL_RADIUS)
    ball = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    ball.data.materials.append(material("hoverball_metal", (0.18, 0.2, 0.23, 1.0), 0.9, 0.3))
    bpy.ops.mesh.primitive_torus_add(major_radius=BAND_RADIUS, minor_radius=BAND_THICKNESS, major_segments=48, minor_segments=8)
    band = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    band.data.materials.append(material("hoverball_glow", (0.3, 0.8, 1.0, 1.0), 0.0, 0.4, (0.3, 0.8, 1.0, 1.0)))
    bpy.ops.object.select_all(action="DESELECT")
    ball.select_set(True)
    band.select_set(True)
    bpy.context.view_layer.objects.active = ball
    bpy.ops.object.join()
    ball.name = "hoverball"
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
