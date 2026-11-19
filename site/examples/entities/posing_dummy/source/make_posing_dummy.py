"""Builds the posing dummy the Entities page's ragdoll example spawns: a plain figure of boxes,
each part moving with one bone, standing 1.75 m tall with its arms down. Its knees and elbows are
bent a little, so their hinges bend the way knees and elbows do.

    blender --background --python source/make_posing_dummy.py -- assets/models/posing_dummy.glb

Hands, feet, and the top of the head are bones of their own, so the forearms, shins, and head
reach all the way to them when the game makes the ragdoll's capsules.
"""

import sys

import bpy

BONES = [
    ("pelvis", None, (0, 0, 0.95), (0, 0, 1.05)),
    ("spine", "pelvis", (0, 0, 1.05), (0, 0, 1.30)),
    ("chest", "spine", (0, 0, 1.30), (0, 0, 1.50)),
    ("head", "chest", (0, 0, 1.53), (0, 0, 1.75)),
    ("head_top", "head", (0, 0, 1.75), (0, 0, 1.80)),
    ("upperarm_l", "chest", (0.20, 0, 1.45), (0.24, 0.03, 1.17)),
    ("lowerarm_l", "upperarm_l", (0.24, 0.03, 1.17), (0.27, -0.03, 0.92)),
    ("hand_l", "lowerarm_l", (0.27, -0.03, 0.92), (0.28, -0.05, 0.82)),
    ("upperarm_r", "chest", (-0.20, 0, 1.45), (-0.24, 0.03, 1.17)),
    ("lowerarm_r", "upperarm_r", (-0.24, 0.03, 1.17), (-0.27, -0.03, 0.92)),
    ("hand_r", "lowerarm_r", (-0.27, -0.03, 0.92), (-0.28, -0.05, 0.82)),
    ("thigh_l", "pelvis", (0.10, 0, 0.95), (0.11, -0.04, 0.52)),
    ("calf_l", "thigh_l", (0.11, -0.04, 0.52), (0.11, 0, 0.08)),
    ("foot_l", "calf_l", (0.11, 0, 0.08), (0.11, -0.15, 0.03)),
    ("thigh_r", "pelvis", (-0.10, 0, 0.95), (-0.11, -0.04, 0.52)),
    ("calf_r", "thigh_r", (-0.11, -0.04, 0.52), (-0.11, 0, 0.08)),
    ("foot_r", "calf_r", (-0.11, 0, 0.08), (-0.11, -0.15, 0.03)),
]

PARTS = [
    ("pelvis", (0, 0, 1.0), (0.32, 0.18, 0.16)),
    ("spine", (0, 0, 1.18), (0.28, 0.16, 0.24)),
    ("chest", (0, 0, 1.40), (0.38, 0.21, 0.24)),
    ("head", (0, 0, 1.64), (0.19, 0.21, 0.23)),
    ("upperarm_l", (0.22, 0, 1.31), (0.09, 0.09, 0.28)),
    ("lowerarm_l", (0.255, 0, 1.045), (0.08, 0.08, 0.25)),
    ("hand_l", (0.275, 0, 0.87), (0.06, 0.09, 0.10)),
    ("upperarm_r", (-0.22, 0, 1.31), (0.09, 0.09, 0.28)),
    ("lowerarm_r", (-0.255, 0, 1.045), (0.08, 0.08, 0.25)),
    ("hand_r", (-0.275, 0, 0.87), (0.06, 0.09, 0.10)),
    ("thigh_l", (0.105, 0, 0.735), (0.13, 0.13, 0.42)),
    ("calf_l", (0.11, 0, 0.30), (0.10, 0.10, 0.42)),
    ("foot_l", (0.11, -0.05, 0.04), (0.10, 0.24, 0.08)),
    ("thigh_r", (-0.105, 0, 0.735), (0.13, 0.13, 0.42)),
    ("calf_r", (-0.11, 0, 0.30), (0.10, 0.10, 0.42)),
    ("foot_r", (-0.11, -0.05, 0.04), (0.10, 0.24, 0.08)),
]


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def build_armature():
    bpy.ops.object.armature_add(location=(0, 0, 0))
    armature = bpy.context.object
    armature.name = "posing_dummy"
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.data.edit_bones
    bones.remove(bones[0])
    made = {}
    for name, parent, head, tail in BONES:
        bone = bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = made[parent]
        made[name] = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def dummy_material():
    material = bpy.data.materials.new("dummy")
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (0.85, 0.62, 0.22, 1.0)
    shader.inputs["Roughness"].default_value = 0.6
    return material


def build_body(armature):
    material = dummy_material()
    parts = []
    for bone, center, size in PARTS:
        bpy.ops.mesh.primitive_cube_add(size=1, location=center)
        part = bpy.context.object
        part.scale = size
        bpy.ops.object.transform_apply(scale=True)
        group = part.vertex_groups.new(name=bone)
        group.add([vertex.index for vertex in part.data.vertices], 1.0, "REPLACE")
        part.data.materials.append(material)
        parts.append(part)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "body"
    body.parent = armature
    modifier = body.modifiers.new("skeleton", "ARMATURE")
    modifier.object = armature


bpy.ops.wm.read_factory_settings(use_empty=True)
rig = build_armature()
build_body(rig)
bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_animations=False)
