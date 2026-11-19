"""Breaks props into pieces for Base's breakables addon.

    blender --background --factory-startup --python tools/blender/break_into_pieces.py -- \
        base/true wine_bottle:6:health=4 ceramic_vase:7:health=8

For each model: the model, its piece count, and its health. The model is cut
into that many chunks around random points on its surface (Voronoi cells),
the cut faces are closed so a chunk looks solid (hollow things stay hollow),
and every chunk is saved as a node of assets/models/<model>_pieces.glb. Each
chunk keeps its place, so pieces spawned where the prop was line up with it
exactly. The pieces file has no pictures: each piece wears the prop's own
materials (materials_from), so breaking costs almost nothing to download.
models.toml gets an entry for each piece (<model>_piece_1, ...),
sharing the prop's weight, and the prop's entry gets `health` and `pieces`.

Running it again for a model replaces its pieces. Add seed=<number> to get a
different break, and grain=<x|y|z> (in Blender's directions, z up) for wood:
the chunks come out as long splinters along the grain, stretch=<number>
times longer than wide (default 4).
"""

import math
import pathlib
import random
import re
import sys
import tomllib

import bmesh
import bpy
from mathutils import Matrix, Vector

# Pieces smaller than this across (meters) aren't worth a physics body.
SMALLEST_PIECE = 0.015
# How many meters one texture repeat covers on a cut face.
CUT_FACE_METERS = 0.3
# Edges bent more than this stay hard after the seams are welded.
SHARP_DEGREES = 35.0


def arguments():
    args = sys.argv[sys.argv.index("--") + 1:]
    mod_folder = pathlib.Path(args[0]).resolve()
    jobs = []
    for text in args[1:]:
        name, count, *options = text.split(":")
        settings = dict(option.split("=", 1) for option in options)
        grain = "xyz".index(settings["grain"]) if "grain" in settings else None
        jobs.append((name, int(count), float(settings["health"]), int(settings.get("seed", 1)),
                     grain, float(settings.get("stretch", 4.0))))
    return mod_folder, jobs


def model_entries(mod_folder):
    text = (mod_folder / "assets" / "models.toml").read_text(encoding="utf-8")
    return {entry["name"]: entry for entry in tomllib.loads(text).get("model", [])}


def load_as_one_mesh(path, node=None):
    """The model's meshes (only `node`'s, for a file of several models), in
    place, as one bmesh with all its materials."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    materials = []
    combined = bmesh.new()
    meshes = [item for item in bpy.context.scene.objects if item.type == "MESH"]
    if node:
        meshes = [item for item in meshes if item.name == node or item.data.name == node]
    for model in meshes:
        part = bmesh.new()
        part.from_mesh(model.data)
        part.transform(model.matrix_world)
        offset = len(materials)
        materials.extend(slot.material for slot in model.material_slots)
        for face in part.faces:
            face.material_index += offset
        data = bpy.data.meshes.new("part")
        part.to_mesh(data)
        combined.from_mesh(data)
        part.free()
    if not all(edge.is_manifold for edge in combined.edges):
        weld_seams(combined)
    return combined, materials


def weld_seams(mesh):
    """glTF splits a mesh wherever its texture or shading changes, which
    leaves it full of open seams (models made of whole closed parts, like
    boards, don't need this, and welding would join their corners). Welding them makes a solid model closed
    again (each corner keeps its own texture position), and edges bent
    sharply are marked hard so they still shade hard."""
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts[:], dist=1e-5)
    for face in mesh.faces:
        face.smooth = True
    for edge in mesh.edges:
        if len(edge.link_faces) == 2:
            edge.smooth = edge.calc_face_angle(0.0) < math.radians(SHARP_DEGREES)


def seeds_on_surface(mesh, count, rng):
    """Random points spread over the surface by area, so big flat sides get
    as many cuts as small busy ones."""
    faces = [face for face in mesh.faces if face.calc_area() > 0.0]
    weights = [face.calc_area() for face in faces]
    seeds = []
    for face in rng.choices(faces, weights=weights, k=count):
        corners = [vert.co for vert in face.verts]
        mix = [rng.random() for _ in corners]
        total = sum(mix)
        seeds.append(sum((corner * (part / total) for corner, part in zip(corners, mix)), Vector()))
    return seeds


def project_uv(face, uv_layer, normal):
    """Flat texture on a cut face, laid along the cut."""
    across = normal.orthogonal().normalized()
    up = normal.cross(across)
    for loop in face.loops:
        point = loop.vert.co
        loop[uv_layer].uv = (point.dot(across) / CUT_FACE_METERS, point.dot(up) / CUT_FACE_METERS)


def cell(source, seeds, index, is_closed):
    """The part of the model nearer seeds[index] than any other seed."""
    piece = source.copy()
    uv_layer = piece.loops.layers.uv.verify()
    center = seeds[index]
    for other_index, other in enumerate(seeds):
        if other_index == index or not piece.faces:
            continue
        normal = (other - center).normalized()
        result = bmesh.ops.bisect_plane(
            piece, geom=piece.verts[:] + piece.edges[:] + piece.faces[:], dist=1e-6,
            plane_co=(center + other) / 2, plane_no=normal, clear_outer=True)
        if not is_closed:
            continue
        edges = [item for item in result["geom_cut"]
                 if isinstance(item, bmesh.types.BMEdge) and item.is_valid and item.is_boundary]
        if not edges:
            continue
        material = edges[0].link_faces[0].material_index if edges[0].link_faces else 0
        filled = bmesh.ops.triangle_fill(piece, use_beauty=True, use_dissolve=False, edges=edges, normal=normal)
        for face in [item for item in filled["geom"] if isinstance(item, bmesh.types.BMFace)]:
            face.material_index = material
            if face.normal.dot(normal) < 0.0:
                face.normal_flip()
            project_uv(face, uv_layer, normal)
    return piece


def size_of(mesh):
    if not mesh.verts:
        return 0.0
    low = Vector([min(vert.co[axis] for vert in mesh.verts) for axis in range(3)])
    high = Vector([max(vert.co[axis] for vert in mesh.verts) for axis in range(3)])
    return (high - low).length


def break_model(mod_folder, entry, count, seed, grain, stretch):
    source, materials = load_as_one_mesh(mod_folder / "assets" / entry["file"], entry.get("node"))
    is_closed = all(edge.is_manifold for edge in source.edges)
    # Wood splits along its grain: the model is squeezed along the grain,
    # cut into even cells, and stretched back, so each cell comes out long
    # and thin the way the grain runs.
    squeeze = Matrix.Identity(4)
    if grain is not None:
        squeeze[grain][grain] = 1.0 / stretch
        source.transform(squeeze)
    seeds = seeds_on_surface(source, count, random.Random(seed))
    for model in list(bpy.data.objects):
        bpy.data.objects.remove(model)
    pieces = []
    for index in range(count):
        piece = cell(source, seeds, index, is_closed)
        if size_of(piece) < SMALLEST_PIECE / (stretch if grain is not None else 1.0):
            piece.free()
            continue
        piece.transform(squeeze.inverted())
        node = f"piece_{len(pieces) + 1}"
        data = bpy.data.meshes.new(node)
        piece.to_mesh(data)
        piece.free()
        for material in materials:
            data.materials.append(material)
        model = bpy.data.objects.new(node, data)
        bpy.context.scene.collection.objects.link(model)
        pieces.append(node)
    source.free()
    out = mod_folder / "assets" / "models" / f"{entry['name']}_pieces.glb"
    # No pictures: the pieces wear the prop's own materials (materials_from).
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_image_format="NONE")
    print(f"{entry['name']}: {len(pieces)} pieces{'' if is_closed else ' (open mesh, cut faces left open)'}")
    return pieces


def rewrite_entries(mod_folder, name, entry, pieces, health):
    """Drops the model's old pieces, adds the new ones, and gives the model
    its health and pieces."""
    path = mod_folder / "assets" / "models.toml"
    head, *blocks = path.read_text(encoding="utf-8").split("[[model]]\n")
    kept = []
    for block in blocks:
        block_name = re.search(r'^name = "([^"]+)"', block, re.M).group(1)
        # Its pieces, and their pieces in turn.
        if re.fullmatch(re.escape(name) + r"(_piece_\d+)+", block_name):
            continue
        if block_name == name:
            lines = [line for line in block.rstrip("\n").split("\n")
                     if not line.startswith(("health =", "pieces ="))]
            names = ", ".join(f'"{name}_{node}"' for node in pieces)
            block = "\n".join(lines + [f"health = {health:g}", f"pieces = [{names}]"]) + "\n\n"
        kept.append(block)
    mass = round(float(entry.get("mass", 10.0)) / max(len(pieces), 1), 3)
    surface = f'surface = "{entry["surface"]}"\n' if "surface" in entry else ""
    for node in pieces:
        kept.append(f'name = "{name}_{node}"\nfile = "models/{name}_pieces.glb"\nnode = "{node}"\n'
                    f'materials_from = "{name}"\ncollision = "convex"\nmass = {mass:g}\n{surface}\n')
    text = head + "".join("[[model]]\n" + block for block in kept)
    path.write_text(text.rstrip("\n") + "\n", encoding="utf-8", newline="\n")


def main():
    mod_folder, jobs = arguments()
    for name, count, health, seed, grain, stretch in jobs:
        entry = model_entries(mod_folder)[name]
        pieces = break_model(mod_folder, entry, count, seed, grain, stretch)
        rewrite_entries(mod_folder, name, entry, pieces, health)


main()
