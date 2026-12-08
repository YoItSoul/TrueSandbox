"""Builds Base's trailer: a small open trailer on two wheels, with a tongue out front that ends in
a coupler, for a vehicle to tow.

    python source/make_trailer.py

It writes assets/models/trailer.glb (the body, its origin on the ground under its middle, front
toward +z) and trailer_wheel.glb (one wheel, its middle on the origin and its axle along x).
models.toml names the coupler's middle as the point "tongue". Plain Python, no Blender needed.
"""

import json
import math
import os
import struct
from pathlib import Path

MODELS = Path(__file__).resolve().parent.parent / "assets" / "models"

# Where things go, in meters, front toward +z, the trailer's left toward +x.
BED_TOP = 0.5
BED_WIDTH = 1.2
BED_LENGTH = 1.6
SIDE_HEIGHT = 0.28
WHEEL_RADIUS = 0.25
WHEEL_WIDTH = 0.16
WHEEL_X = 0.72
TONGUE = (0.0, 0.42, 1.65)  # the coupler's middle, the point "tongue" in models.toml

PAINT = ((0.62, 0.2, 0.12), 0.3, 0.5)
STEEL = ((0.16, 0.17, 0.19), 0.6, 0.45)
TYRE = ((0.03, 0.03, 0.03), 0.0, 0.9)
HUB = ((0.62, 0.63, 0.66), 0.8, 0.35)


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


def tube(start, end, radius, sides=12):
    """A round bar from start to end, with flat ends."""
    axis = [end[i] - start[i] for i in range(3)]
    length = math.sqrt(sum(a * a for a in axis))
    axis = [a / length for a in axis]
    helper = (1, 0, 0) if abs(axis[0]) < 0.9 else (0, 1, 0)
    side = cross(axis, helper)
    side = [s / math.sqrt(sum(v * v for v in side)) for s in side]
    other = cross(axis, side)
    points, normals, triangles = [], [], []
    for step in range(sides + 1):
        angle = 2 * math.pi * step / sides
        out = [side[i] * math.cos(angle) + other[i] * math.sin(angle) for i in range(3)]
        for end_point in (start, end):
            points.append(tuple(end_point[i] + out[i] * radius for i in range(3)))
            normals.append(tuple(out))
    for step in range(sides):
        a = step * 2
        triangles += [a, a + 2, a + 1, a + 1, a + 2, a + 3]
    for end_point, facing in ((start, [-a for a in axis]), (end, axis)):
        middle = len(points)
        points.append(tuple(end_point))
        normals.append(tuple(facing))
        for step in range(sides):
            angle = 2 * math.pi * step / sides
            out = [side[i] * math.cos(angle) + other[i] * math.sin(angle) for i in range(3)]
            points.append(tuple(end_point[i] + out[i] * radius for i in range(3)))
            normals.append(tuple(facing))
        for step in range(sides):
            a, b = middle + 1 + step, middle + 1 + (step + 1) % sides
            triangles += [middle, a, b] if facing is axis else [middle, b, a]
    return points, normals, triangles


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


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
        "asset": {"version": "2.0", "generator": "make_trailer.py"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": [{"name": name, "mesh": index} for index, (name, _) in enumerate(nodes)],
        "meshes": meshes,
        "materials": materials,
        "buffers": [{"byteLength": len(data)}],
        "bufferViews": views,
        "accessors": accessors,
    }
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * ((4 - len(text) % 4) % 4)
    chunks = struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(data), b"BIN\x00") + bytes(data)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 12 + len(chunks)) + chunks)


def add_primitive(look, shapes, primitives, add_view, accessors, materials):
    color, metallic, roughness = look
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
    materials.append({"pbrMetallicRoughness": {"baseColorFactor": list(color) + [1.0], "metallicFactor": metallic,
                                               "roughnessFactor": roughness}, "doubleSided": True})
    first = len(accessors) - 3
    primitives.append({"attributes": {"POSITION": first, "NORMAL": first + 1}, "indices": first + 2,
                       "material": len(materials) - 1})


def body():
    half_w, half_l = BED_WIDTH / 2, BED_LENGTH / 2
    bed = [box((0, BED_TOP - 0.03, 0), (BED_WIDTH, 0.06, BED_LENGTH))]
    sides = [
        box((half_w - 0.02, BED_TOP + SIDE_HEIGHT / 2, 0), (0.04, SIDE_HEIGHT, BED_LENGTH)),
        box((-half_w + 0.02, BED_TOP + SIDE_HEIGHT / 2, 0), (0.04, SIDE_HEIGHT, BED_LENGTH)),
        box((0, BED_TOP + SIDE_HEIGHT / 2, half_l - 0.02), (BED_WIDTH, SIDE_HEIGHT, 0.04)),
        box((0, BED_TOP + SIDE_HEIGHT / 2, -half_l + 0.02), (BED_WIDTH, SIDE_HEIGHT, 0.04)),
    ]
    under = BED_TOP - 0.08
    frame = [
        tube((0.4, under, half_l), TONGUE, 0.03),
        tube((-0.4, under, half_l), TONGUE, 0.03),
        tube((WHEEL_X, WHEEL_RADIUS, 0), (-WHEEL_X, WHEEL_RADIUS, 0), 0.03),
        tube((0.4, under, -half_l), (0.4, under, half_l), 0.03),
        tube((-0.4, under, -half_l), (-0.4, under, half_l), 0.03),
        box((0, TONGUE[1] + 0.02, TONGUE[2] - 0.04), (0.1, 0.08, 0.14)),
    ]
    guards = [box((side * WHEEL_X, WHEEL_RADIUS * 2 + 0.04, 0), (WHEEL_WIDTH + 0.06, 0.03, WHEEL_RADIUS * 2.2)) for side in (1, -1)]
    return [("trailer", [(PAINT, bed + sides + guards), (STEEL, frame)])]


def wheel():
    half = WHEEL_WIDTH / 2
    tyre = tube((-half, 0, 0), (half, 0, 0), WHEEL_RADIUS, 24)
    hubs = [tube((side * half, 0, 0), (side * (half + 0.01), 0, 0), WHEEL_RADIUS * 0.55, 16) for side in (1, -1)]
    return [("wheel", [(TYRE, [tyre]), (HUB, hubs)])]


if __name__ == "__main__":
    os.makedirs(MODELS, exist_ok=True)
    write_glb(MODELS / "trailer.glb", body())
    write_glb(MODELS / "trailer_wheel.glb", wheel())
    print("Wrote", MODELS / "trailer.glb", "and", MODELS / "trailer_wheel.glb")
