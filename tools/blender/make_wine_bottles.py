"""Turns Poly Haven's wine_bottles_01 (four bottles in one model, with printed
labels) into four plain bottles: the labels come off, so the props carry no
writing, and each bottle becomes its own model, centered on its middle.

    blender --background --factory-startup --python tools/blender/make_wine_bottles.py -- base/true

Reads assets/models/wine_bottles.glb (import it first with
tools/polyhaven/import_polyhaven.py) and writes wine_bottle_<glass>.glb.
"""

import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

MOD = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()
MODELS = MOD / "assets" / "models"
# Labels are their own materials, named after the wine on them; the glass,
# the wine inside, and the foil seal are the rest.
PREFIX = "wine_bottles_01_"
KEEP = ("glass_", "wine_", "seal_")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(MODELS / "wine_bottles.glb"))
source = next(item for item in bpy.context.scene.objects if item.type == "MESH")
mesh = bmesh.new()
mesh.from_mesh(source.data)
mesh.transform(source.matrix_world)
names = [slot.material.name if slot.material else "" for slot in source.material_slots]
labels = [face for face in mesh.faces
          if not names[face.material_index].removeprefix(PREFIX).startswith(KEEP)]
bmesh.ops.delete(mesh, geom=labels, context="FACES")
mesh.faces.ensure_lookup_table()
mesh.faces.index_update()

# Each bottle is a few loose parts (glass, wine, seal) standing in a row,
# so parts are grouped by where they stand along the row.
parts = []
seen = set()
for face in mesh.faces:
    if face.index in seen:
        continue
    group, todo = set(), [face]
    while todo:
        current = todo.pop()
        if current.index in group:
            continue
        group.add(current.index)
        todo.extend(other for edge in current.edges for other in edge.link_faces)
    seen |= group
    middle = sum((vert.co for index in group for vert in mesh.faces[index].verts), Vector())
    middle /= sum(len(mesh.faces[index].verts) for index in group)
    parts.append((middle.x, group))
parts.sort(key=lambda part: part[0])
bottles = []
for x, group in parts:
    if bottles and abs(x - bottles[-1][0]) < 0.06:
        bottles[-1][1].update(group)
    else:
        bottles.append([x, set(group)])

for _, group in bottles:
    bottle = mesh.copy()
    bottle.faces.ensure_lookup_table()
    bmesh.ops.delete(bottle, geom=[face for face in bottle.faces if face.index not in group], context="FACES")
    glass = next(names[face.material_index] for face in bottle.faces if "glass" in names[face.material_index])
    name = "wine_bottle_" + glass.rsplit("_", 1)[-1]
    low = Vector([min(vert.co[axis] for vert in bottle.verts) for axis in range(3)])
    high = Vector([max(vert.co[axis] for vert in bottle.verts) for axis in range(3)])
    bmesh.ops.translate(bottle, verts=bottle.verts[:], vec=-(low + high) / 2)
    data = bpy.data.meshes.new(name)
    bottle.to_mesh(data)
    for slot in source.material_slots:
        data.materials.append(slot.material)
    model = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(model)
    for other in bpy.context.scene.objects:
        other.select_set(other == model)
    bpy.ops.export_scene.gltf(filepath=str(MODELS / f"{name}.glb"), export_format="GLB", use_selection=True)
    size = high - low
    print(f"{name}: {size.x * 100:.0f} x {size.y * 100:.0f} x {size.z * 100:.0f} cm")
