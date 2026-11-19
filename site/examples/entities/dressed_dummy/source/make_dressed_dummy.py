"""Builds the dressed dummy the Entities page's parts example spawns: the posing dummy's figure of
boxes, plus clothes that are meshes of their own, each moving with one bone, in a plain light
gray the game can tint: a cap, a helmet, a vest, and a backpack. models.toml groups them into
parts (hat, vest, pack), and each dummy shows its own choice of each.

    blender --background --python source/make_dressed_dummy.py -- assets/models/dressed_dummy.glb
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

BODY = [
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


CLOTHES = [
    ("cap", "head", [((0, -0.01, 1.77), (0.21, 0.23, 0.05)), ((0, -0.15, 1.755), (0.17, 0.08, 0.02))]),
    ("helmet", "head", [((0, 0, 1.73), (0.25, 0.27, 0.16)), ((0, -0.09, 1.66), (0.23, 0.08, 0.05))]),
    ("vest", "chest", [((0, 0, 1.36), (0.42, 0.25, 0.30))]),
    ("backpack", "chest", [((0, 0.19, 1.33), (0.30, 0.16, 0.36)), ((0, 0.19, 1.53), (0.24, 0.12, 0.06))]),
]


def output_path():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("Give the .glb path to write after --")
    return arguments[0]


def build_armature():
    bpy.ops.object.armature_add(location=(0, 0, 0))
    armature = bpy.context.object
    armature.name = "dressed_dummy"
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


def plain_material(name, color):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = 0.6
    return material


def boxes(pieces, bone, material):
    made = []
    for center, size in pieces:
        bpy.ops.mesh.primitive_cube_add(size=1, location=center)
        box = bpy.context.object
        box.scale = size
        bpy.ops.object.transform_apply(scale=True)
        group = box.vertex_groups.new(name=bone)
        group.add([vertex.index for vertex in box.data.vertices], 1.0, "REPLACE")
        box.data.materials.append(material)
        made.append(box)
    return made


def joined(parts, name, armature):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    mesh = bpy.context.object
    mesh.name = name
    mesh.data.name = name
    mesh.parent = armature
    mesh.modifiers.new("skeleton", "ARMATURE").object = armature
    return mesh


def build(armature):
    skin = plain_material("dummy", (0.85, 0.62, 0.22, 1.0))
    body = []
    for bone, center, size in BODY:
        body += boxes([(center, size)], bone, skin)
    joined(body, "body", armature)
    cloth = plain_material("cloth", (0.8, 0.8, 0.8, 1.0))
    for name, bone, pieces in CLOTHES:
        joined(boxes(pieces, bone, cloth), name, armature)


bpy.ops.wm.read_factory_settings(use_empty=True)
rig = build_armature()
build(rig)
bpy.ops.export_scene.gltf(filepath=output_path(), export_format="GLB", export_animations=False)
