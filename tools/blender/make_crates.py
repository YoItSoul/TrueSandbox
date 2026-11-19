"""Makes the crates mod's two wooden crates, built from boards like real ones,
and the boards they break into.

    blender --background --factory-startup --python tools/blender/make_crates.py -- base/crates

Each side is four slats with gaps between them, held by a frame of battens
and a diagonal brace. The wood is the shared true/plywood texture, so the
files carry no pictures. When a crate breaks, each side comes apart in two
halves (two slats with their battens), so a crate breaks into twelve pieces.
"""

import math
import pathlib
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUTPUT_FOLDER = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()
MODELS = OUTPUT_FOLDER / "assets" / "models"

WOOD = "true/plywood"
SLATS = 4
# Sizes for a 1 m crate; smaller crates scale down, but never below these.
BOARD_THICKNESS = 0.025
BATTEN_WIDTH = 0.11
SLAT_GAP = 0.012
# How many meters one repeat of the wood picture covers.
TEXTURE_METERS = 1.0

CRATES = [
    # name, side in meters, kilograms, health
    ("crate_small", 0.5, 5.0, 35),
    ("crate_large", 1.0, 20.0, 70),
]

# Each side: its outward direction, and the two directions along it.
SIDES = [
    (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))),
    (Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))),
    (Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0))),
    (Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))),
    (Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))),
    (Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((1, 0, 0))),
]


def add_board(mesh, uv_layer, center, length_axis, width_axis, length, width, thickness, rng):
    """One board: a box with the grain running along its length, each board
    showing a different part of the picture."""
    depth_axis = length_axis.cross(width_axis)
    shift = (rng.random(), rng.random())
    corners = {}
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                point = (center + length_axis * (x * length / 2) + width_axis * (y * width / 2)
                         + depth_axis * (z * thickness / 2))
                corners[(x, y, z)] = mesh.verts.new(point)
    quads = [
        [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)],
        [(-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1)],
        [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
        [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)],
        [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)],
        [(1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)],
    ]
    for quad in quads:
        face = mesh.faces.new([corners[key] for key in quad])
        for loop, key in zip(face.loops, quad):
            along = key[0] * length / 2
            across = key[1] * width / 2 + key[2] * thickness / 2
            loop[uv_layer].uv = (along / TEXTURE_METERS + shift[0], across / TEXTURE_METERS + shift[1])
    return mesh


def side_halves(side, normal, along, across, rng):
    """The boards of one side, as two halves, each its own mesh."""
    thickness = max(BOARD_THICKNESS * side, 0.015)
    batten = max(BATTEN_WIDTH * side, 0.05)
    gap = max(SLAT_GAP * side, 0.006)
    half = side / 2
    halves = [bmesh.new(), bmesh.new()]
    layers = [mesh.loops.layers.uv.verify() for mesh in halves]
    # Slats sit under the frame, running along `along`.
    inner = side - 2 * thickness
    slat_width = (inner - (SLATS - 1) * gap) / SLATS
    slat_depth = normal * (half - thickness * 1.5)
    for index in range(SLATS):
        offset = -inner / 2 + slat_width / 2 + index * (slat_width + gap)
        which = 0 if index < SLATS // 2 else 1
        add_board(halves[which], layers[which], slat_depth + across * offset, along, across,
                  inner, slat_width, thickness, rng)
    # The frame sits on the outside: two battens along each direction.
    frame_depth = normal * (half - thickness / 2)
    for sign, which in ((-1, 0), (1, 1)):
        add_board(halves[which], layers[which], frame_depth + across * (sign * (half - batten / 2)),
                  along, across, side, batten, thickness, rng)
        add_board(halves[which], layers[which], frame_depth + along * (sign * (half - batten / 2)),
                  across, along, side - 2 * batten, batten, thickness, rng)
    # A diagonal brace from corner to corner inside the frame.
    span = side - 2 * batten
    angle = math.atan2(1.0, 1.0)
    diagonal = (Matrix.Rotation(angle, 3, normal) @ along).normalized()
    add_board(halves[0], layers[0], frame_depth, diagonal, normal.cross(diagonal),
              span * math.sqrt(2) - batten, batten * 0.9, thickness, rng)
    # Boards laid along some directions come out inside out; turn every
    # face to point away from its board.
    for mesh in halves:
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    return halves


def mesh_object(name, mesh, material):
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    data.materials.append(material)
    model = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(model)
    return model


def export(objects, path):
    for model in bpy.context.scene.objects:
        model.select_set(model in objects)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_image_format="NONE")


def make_crate(name, side, material, rng):
    whole = bmesh.new()
    pieces = []
    for normal, along, across in SIDES:
        for half in side_halves(side, normal, along, across, rng):
            data = bpy.data.meshes.new("half")
            half.to_mesh(data)
            whole.from_mesh(data)
            pieces.append(mesh_object(f"piece_{len(pieces) + 1}", half, material))
    crate = mesh_object(name, whole, material)
    export([crate], MODELS / f"{name}.glb")
    export(pieces, MODELS / f"{name}_pieces.glb")
    for model in pieces + [crate]:
        bpy.data.objects.remove(model)
    return len(pieces)


def manifest(name, side, mass, health, piece_count):
    names = ", ".join(f'"{name}_piece_{index}"' for index in range(1, piece_count + 1))
    lines = [f'[[model]]\nname = "{name}"\nsurface = "wood"\nfile = "models/{name}.glb"\n'
             f'collision = "box"\nmass = {mass:g}\nhealth = {health:g}\npieces = [{names}]\n']
    for index in range(1, piece_count + 1):
        lines.append(f'[[model]]\nname = "{name}_piece_{index}"\nsurface = "wood"\n'
                     f'file = "models/{name}_pieces.glb"\nnode = "piece_{index}"\n'
                     f'collision = "convex"\nmass = {mass / piece_count:.3g}\n')
    return lines


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new(WOOD)
    material.diffuse_color = (0.55, 0.42, 0.28, 1.0)
    MODELS.mkdir(parents=True, exist_ok=True)
    entries = []
    for name, side, mass, health in CRATES:
        count = make_crate(name, side, material, random.Random(name))
        entries.extend(manifest(name, side, mass, health, count))
    (OUTPUT_FOLDER / "assets" / "models.toml").write_text("\n".join(entries), encoding="utf-8", newline="\n")
    print(f"Made {len(CRATES)} crates in {OUTPUT_FOLDER}")


main()
