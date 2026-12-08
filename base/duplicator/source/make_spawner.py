"""Builds the duplicator's contraption spawner: a squat steel block with a glowing pad on top,
where the copy it spawns appears.

    python source/make_spawner.py

It writes assets/models/spawner.glb, its origin on the ground under its middle, its pad at
PAD_TOP. Plain Python, no Blender needed.
"""

import json
import math
import os
import struct
from pathlib import Path

MODELS = Path(__file__).resolve().parent.parent / "assets" / "models"

# Sizes, in meters.
WIDTH = 0.5
HEIGHT = 0.2
RIM = 0.04
PAD_TOP = 0.22

# Each look: color, metallic, roughness, and how brightly it glows (0 for not at all).
STEEL = ((0.18, 0.19, 0.21), 0.7, 0.4, 0)
TRIM = ((0.55, 0.57, 0.6), 0.8, 0.3, 0)
PAD = ((0.25, 0.75, 1.0), 0.0, 0.4, 3.0)


def rotated_x(point, degrees):
    angle = math.radians(degrees)
    x, y, z = point
    return (x, y * math.cos(angle) - z * math.sin(angle), y * math.sin(angle) + z * math.cos(angle))


def box(middle, size, lean=0.0):
    """A box's corners and flat faces, turned back by lean degrees about x."""
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    faces = [
        ((1, 0, 0), [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)]),
        ((-1, 0, 0), [(-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz), (-hx, -hy, -hz)]),
        ((0, 1, 0), [(-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz)]),
        ((0, -1, 0), [(-hx, -hy, hz), (-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz)]),
        ((0, 0, 1), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
        ((0, 0, -1), [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)]),
    ]
    points, normals, triangles = [], [], []
    for normal, corners in faces:
        first = len(points)
        for corner in corners:
            x, y, z = rotated_x(corner, -lean)
            points.append((x + middle[0], y + middle[1], z + middle[2]))
            normals.append(rotated_x(normal, -lean))
        triangles += [first, first + 1, first + 2, first, first + 2, first + 3]
    return points, normals, triangles


def write_glb(path, nodes):
    """nodes: (name, parts) pairs, each part a (material, [shapes]) pair, each shape (points,
    normals, triangles). Each node is a mesh of the same name."""
    data = bytearray()
    views, accessors, materials, meshes = [], [], [], []

    def add_view(raw, target):
        while len(data) % 4:
            data.append(0)
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": len(raw), "target": target})
        data.extend(raw)
        return len(views) - 1

    for name, parts in nodes:
        meshes.append({"name": name, "primitives": []})
        for material, shapes in parts:
            add_primitive(material, shapes, meshes[-1]["primitives"], add_view, accessors, materials)
    while len(data) % 4:
        data.append(0)
    gltf = {
        "asset": {"version": "2.0", "generator": "make_spawner.py"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": [{"name": name, "mesh": index} for index, (name, _) in enumerate(nodes)],
        "meshes": meshes,
        "materials": materials,
        "buffers": [{"byteLength": len(data)}],
        "bufferViews": views,
        "accessors": accessors,
        "extensionsUsed": ["KHR_materials_emissive_strength"],
    }
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * ((4 - len(text) % 4) % 4)
    chunks = struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(data), b"BIN\x00") + bytes(data)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 12 + len(chunks)) + chunks)


def add_primitive(look, shapes, primitives, add_view, accessors, materials):
    color, metallic, roughness, glow = look
    points, normals, triangles = [], [], []
    for shape_points, shape_normals, shape_triangles in shapes:
        triangles += [len(points) + t for t in shape_triangles]
        points += shape_points
        normals += shape_normals
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    position = add_view(struct.pack("<%df" % (len(points) * 3), *[v for p in points for v in p]), 34962)
    normal = add_view(struct.pack("<%df" % (len(normals) * 3), *[v for n in normals for v in n]), 34962)
    index = add_view(struct.pack("<%dI" % len(triangles), *triangles), 34963)
    accessors += [
        {"bufferView": position, "componentType": 5126, "count": len(points), "type": "VEC3", "min": low, "max": high},
        {"bufferView": normal, "componentType": 5126, "count": len(normals), "type": "VEC3"},
        {"bufferView": index, "componentType": 5125, "count": len(triangles), "type": "SCALAR"},
    ]
    material = {"pbrMetallicRoughness": {"baseColorFactor": list(color) + [1.0], "metallicFactor": metallic,
                                         "roughnessFactor": roughness}, "doubleSided": True}
    if glow:
        material["emissiveFactor"] = list(color)
        material["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": glow}}
    materials.append(material)
    first = len(accessors) - 3
    primitives.append({"attributes": {"POSITION": first, "NORMAL": first + 1}, "indices": first + 2,
                       "material": len(materials) - 1})


def spawner():
    body = [box((0, HEIGHT / 2, 0), (WIDTH, HEIGHT, WIDTH))]
    half = WIDTH / 2 - RIM / 2
    rim = [
        box((half, HEIGHT + RIM / 4, 0), (RIM, RIM / 2, WIDTH)),
        box((-half, HEIGHT + RIM / 4, 0), (RIM, RIM / 2, WIDTH)),
        box((0, HEIGHT + RIM / 4, half), (WIDTH, RIM / 2, RIM)),
        box((0, HEIGHT + RIM / 4, -half), (WIDTH, RIM / 2, RIM)),
    ]
    inner = WIDTH - 2 * RIM
    pad = [box((0, (HEIGHT + PAD_TOP) / 2, 0), (inner, PAD_TOP - HEIGHT, inner))]
    return [("spawner", [(STEEL, body), (TRIM, rim), (PAD, pad)])]


if __name__ == "__main__":
    os.makedirs(MODELS, exist_ok=True)
    write_glb(MODELS / "spawner.glb", spawner())
    print("Wrote", MODELS / "spawner.glb")
