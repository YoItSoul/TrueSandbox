"""Draws a map's grime as one Blender object with the "grime" look.

grime.py (leaks down the walls) and floor_grime.py (dirt along the walls' feet, oil stains) pick
the pieces; each is a quad with a picture that's white where it leaves things alone. Leaks are
the ambientCG drips with a soft wash of the same drips blurred under them, darkened by the spec's
strength and faded toward their sides and bottom. The game multiplies what's behind by them, so
they're kept out of the bake.
"""

import bmesh
import bpy
import numpy

import floor_grime
import grime
import grime_pictures

SIDE_FADE = 0.12
BOTTOM_FADE = 0.4
WASH = 0.15
WASH_REACH = (90, 24)


def fade_mask(width, height):
    """1 in the middle of the picture, falling to 0 at its sides and bottom (row 0 is the bottom)."""
    across = numpy.linspace(0.0, 1.0, width)
    up = numpy.linspace(0.0, 1.0, height)
    sides = numpy.clip(numpy.minimum(across, 1.0 - across) / SIDE_FADE, 0.0, 1.0)
    bottom = numpy.clip(up / BOTTOM_FADE, 0.0, 1.0)
    return numpy.outer(bottom, sides)


def leak_shades(decal, strength, cache):
    source = bpy.data.images.load(str(cache / "decals" / decal / "color.jpg"))
    width, height = source.size
    values = numpy.empty(len(source.pixels), dtype=numpy.float32)
    source.pixels.foreach_get(values)
    bpy.data.images.remove(source)
    drips = 1.0 - values.reshape(height, width, -1)[:, :, 0]
    wash = grime_pictures.blurred(drips, *WASH_REACH)
    wash /= max(float(wash.max()), 1e-6)
    return numpy.clip(1.0 - strength * (drips + WASH * wash) * fade_mask(width, height), 0.0, 1.0)


def shades_for(picture, cache):
    kind, *details = picture
    if kind == "leak":
        return leak_shades(*details, cache)
    if kind == "edge":
        return grime_pictures.edge_picture(*details)
    return grime_pictures.oil_picture(*details)


def grime_material(picture, cache):
    name = "grime_" + "_".join(f"{part:g}" if isinstance(part, float) else str(part) for part in picture)
    shades = shades_for(picture, cache)
    height, width = shades.shape
    image = bpy.data.images.new(name, width, height, alpha=False)
    image.pixels.foreach_set(numpy.dstack([shades, shades, shades, numpy.ones_like(shades)]).ravel().astype(numpy.float32))
    image.pack()
    material = bpy.data.materials.new(name)
    material.use_backface_culling = False
    tree = material.node_tree
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    tree.links.new(texture.outputs["Color"], tree.nodes["Principled BSDF"].inputs["Base Color"])
    return material


def add_grime(spec, cache):
    """Every grime piece on the map as one object, a material per picture."""
    pieces = grime.stain(spec) + floor_grime.stain(spec)
    mesh = bpy.data.meshes.new(f"{spec['id']}_grime")
    shape = bmesh.new()
    uv = shape.loops.layers.uv.new("UVMap")
    materials = {}
    for piece in pieces:
        if piece["picture"] not in materials:
            materials[piece["picture"]] = len(materials)
            mesh.materials.append(grime_material(piece["picture"], cache))
        face = shape.faces.new([shape.verts.new((x, -y, z)) for x, y, z in piece["corners"]])
        face.material_index = materials[piece["picture"]]
        repeat = piece["repeat"]
        for loop, corner in zip(face.loops, ((0, 0), (repeat, 0), (repeat, 1), (0, 1))):
            loop[uv].uv = corner
    shape.to_mesh(mesh)
    shape.free()
    item = bpy.data.objects.new(f"{spec['id']}_grime", mesh)
    bpy.context.scene.collection.objects.link(item)
    item["look"] = "grime"
    item.hide_render = True
    print(f"Grimed {spec['id']} with {len(pieces)} stains")
    return item
