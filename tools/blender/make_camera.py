"""Builds the tool gun's film camera model.

Run with Blender in the background:

    blender --background --python tools/blender/make_camera.py -- base/tools/assets/models/camera.glb

A dark box with rounded corners, a short lens with a ring of grip around
it, a hood at its front, and a handle on top. The front of the lens sits
at the origin and the camera looks along +Y in Blender, which is -Z in
the game, the way a camera's view goes: so looking through it, the eye is
at the lens and the whole body is behind it, out of the picture.
"""

import sys

import bpy

BODY_SIZE = (0.11, 0.17, 0.12)  # across, front to back, high
LENS_RADIUS = 0.034
LENS_LENGTH = 0.06
GRIP_RADIUS = 0.038
GRIP_LENGTH = 0.025
HOOD_RADIUS = 0.042
HOOD_LENGTH = 0.012
HANDLE_SIZE = (0.022, 0.12, 0.02)
HANDLE_RAISE = 0.03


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


def box(size, center, finish, bevel):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    made = bpy.context.active_object
    made.scale = size
    bpy.ops.object.transform_apply(scale=True)
    rounded = made.modifiers.new("rounded", "BEVEL")
    rounded.width = bevel
    rounded.segments = 3
    bpy.ops.object.modifier_apply(modifier=rounded.name)
    made.data.materials.append(finish)
    return made


def tube(radius, length, front, finish):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=radius, depth=length,
                                        location=(0, front - length / 2, 0), rotation=(1.5708, 0, 0))
    made = bpy.context.active_object
    made.data.materials.append(finish)
    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body_finish = material("camera_body", (0.06, 0.065, 0.07, 1.0), 0.2, 0.55)
    lens_finish = material("camera_lens", (0.02, 0.02, 0.025, 1.0), 0.6, 0.25)
    grip_finish = material("camera_grip", (0.12, 0.12, 0.13, 1.0), 0.0, 0.9)
    body_front = -(LENS_LENGTH + HOOD_LENGTH)
    body_center = (0, body_front - BODY_SIZE[1] / 2, 0)
    handle_center = (0, body_center[1], BODY_SIZE[2] / 2 + HANDLE_RAISE)
    parts = [
        box(BODY_SIZE, body_center, body_finish, 0.012),
        box(HANDLE_SIZE, handle_center, body_finish, 0.006),
        box((HANDLE_SIZE[0], 0.02, HANDLE_RAISE), (0, handle_center[1] - 0.045, BODY_SIZE[2] / 2 + HANDLE_RAISE / 2),
            body_finish, 0.004),
        box((HANDLE_SIZE[0], 0.02, HANDLE_RAISE), (0, handle_center[1] + 0.045, BODY_SIZE[2] / 2 + HANDLE_RAISE / 2),
            body_finish, 0.004),
        tube(LENS_RADIUS, LENS_LENGTH, -HOOD_LENGTH, lens_finish),
        tube(GRIP_RADIUS, GRIP_LENGTH, -HOOD_LENGTH - 0.012, grip_finish),
        tube(HOOD_RADIUS, HOOD_LENGTH, 0.0, lens_finish),
    ]
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = "camera"
    bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_yup=True)


main()
