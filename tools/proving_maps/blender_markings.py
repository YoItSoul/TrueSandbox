"""Paints a map's ground markings (specs/markings.json) as worn, cut-out lines in Blender.

Each line is a row of quads just above the ground, none longer than a few meters. Its picture is the paint's color with a wear mask
in the alpha: the glTF export marks the material as a cut-out (alpha through a Round node), so
flaked-off spots show the ground. The lines are baked with the map.
"""

import json
import math

import bpy
import numpy

import blueprint
import grime_pictures

ABOVE_THE_GROUND = 0.006
WEAR_SIZE = (32, 512)
METERS_PER_PICTURE = 2.0
# Lines are cut into pieces this long at most. One long strip would make the lightmap packer
# shrink everything else to fit it, and the whole map's light would turn blurry.
LONGEST_PIECE_M = 3.0


def paint_material(name, color):
    height, width = WEAR_SIZE
    wear = grime_pictures.paint_wear(width, height, sum(map(ord, name)))
    grit = grime_pictures.noise(WEAR_SIZE, 2, 5, wrap=True)
    shade = (0.85 + 0.15 * grit)[:, :, None] * numpy.array(color)[None, None, :]
    pixels = numpy.dstack([shade, wear]).astype(numpy.float32)
    image = bpy.data.images.new(f"paint_{name}", width, height, alpha=True)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    material = bpy.data.materials.new(f"paint_{name}")
    tree = material.node_tree
    shader = tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.85
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    cut = tree.nodes.new("ShaderNodeMath")
    cut.operation = "ROUND"
    tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(texture.outputs["Alpha"], cut.inputs[0])
    tree.links.new(cut.outputs[0], shader.inputs["Alpha"])
    return material


def line_pieces(line, z):
    """The line's quads, each with its corners and how far along the line it starts and ends."""
    (x0, y0), (x1, y1) = line["from"], line["to"]
    length = max(((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5, 1e-6)
    side_x, side_y = -(y1 - y0) / length * line["width_m"] / 2, (x1 - x0) / length * line["width_m"] / 2
    count = max(1, math.ceil(length / LONGEST_PIECE_M))
    pieces = []
    for index in range(count):
        start, end = index / count, (index + 1) / count
        ax, ay = x0 + (x1 - x0) * start, y0 + (y1 - y0) * start
        bx, by = x0 + (x1 - x0) * end, y0 + (y1 - y0) * end
        points = [(ax + side_x, ay + side_y), (bx + side_x, by + side_y), (bx - side_x, by - side_y), (ax - side_x, ay - side_y)]
        pieces.append(([(x, -y, z) for x, y in points], start * length, end * length))
    return pieces


def add_markings(spec):
    """The map's ground markings as one object, or None when it has none."""
    settings = json.loads((blueprint.SPECS / "markings.json").read_text(encoding="utf-8"))
    lines = settings.get(spec["id"], [])
    if not lines:
        return None
    mesh = bpy.data.meshes.new(f"{spec['id']}_markings")
    materials = {name: index for index, name in enumerate(sorted({line["paint"] for line in lines}))}
    for name in materials:
        mesh.materials.append(paint_material(name, settings["paints"][name]))
    vertices, faces, uvs, material_indices = [], [], [], []
    for line in lines:
        z = blueprint.floor_height(spec, *line["from"]) + ABOVE_THE_GROUND
        for corners, start, end in line_pieces(line, z):
            faces.append(list(range(len(vertices), len(vertices) + 4)))
            vertices += corners
            u0, u1 = start / METERS_PER_PICTURE, end / METERS_PER_PICTURE
            uvs += [(u0, 0), (u1, 0), (u1, 1), (u0, 1)]
            material_indices.append(materials[line["paint"]])
    mesh.from_pydata(vertices, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    mesh.polygons.foreach_set("material_index", material_indices)
    item = bpy.data.objects.new(f"{spec['id']}_markings", mesh)
    bpy.context.scene.collection.objects.link(item)
    item["collision"] = "none"
    print(f"Painted {len(lines)} lines on {spec['id']}")
    return item
