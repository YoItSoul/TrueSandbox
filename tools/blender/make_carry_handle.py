"""Builds the carry tool's handle: what a body is dragged by.

Run with Blender in the background:

    blender --background --python tools/blender/make_carry_handle.py -- base/carry/assets/models/carry_handle.glb

A 16 cm cube with a fully see-through material. It's never seen: the
body hangs from it, and its box only keeps the body out of walls.
"""

import sys

import bpy

SIZE = 0.16


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_cube_add(size=SIZE)
    handle = bpy.context.active_object
    handle.name = "carry_handle"
    clear = bpy.data.materials.new("carry_handle_clear")
    clear.use_nodes = True
    shader = clear.node_tree.nodes["Principled BSDF"]
    shader.inputs["Alpha"].default_value = 0.0
    clear.surface_render_method = "BLENDED"
    handle.data.materials.append(clear)
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
