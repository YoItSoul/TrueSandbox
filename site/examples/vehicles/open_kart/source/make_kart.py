"""Builds the open kart the Vehicles pages show: a one-seat frame on four wheels, with a seat and
backrest, two pedals, and a steering wheel on a column, sized so a person sits back against the
backrest with their knees bent to the pedals and their hands on the wheel.

    python source/make_kart.py assets/models

It writes each model standing where the game wants it: kart.glb (the body, its origin on the
ground under its middle, front toward +z), kart_wheel.glb (one wheel, its middle on the origin and
its axle along x), and kart_steering_wheel.glb (its middle on the origin, facing back up its
column toward the driver). The body's nose and engine are meshes of their own, so they're parts
that can be shot off, and kart_nose.glb and kart_engine.glb are the pieces that fall, each with
its origin on its part's point. Plain Python, no Blender needed.
"""

import json
import math
import os
import struct
import sys

# Where things go, in meters, front toward +z, the kart's left toward +x.
FLOOR_TOP = 0.32
CUSHION_TOP = 0.44
SEAT_BACK_Z = -0.58
BACKREST_LEAN_DEGREES = 12
WHEEL_RADIUS = 0.28
WHEEL_WIDTH = 0.2
STEERING_WHEEL = (0.0, 0.93, 0.0)
STEERING_RADIUS = 0.15
COLUMN_FOOT = (0.0, FLOOR_TOP, 0.45)
# Each part that can be shot off: its point, which models.toml names the same.
NOSE_POINT = (0.0, 0.5, 0.75)
ENGINE_POINT = (0.0, 0.47, -0.88)

FRAME = ((0.16, 0.17, 0.19), 0.6, 0.45)
SEAT = ((0.55, 0.07, 0.05), 0.0, 0.7)
TYRE = ((0.03, 0.03, 0.03), 0.0, 0.9)
HUB = ((0.62, 0.63, 0.66), 0.8, 0.35)
PEDAL = ((0.7, 0.7, 0.72), 0.9, 0.3)
GRIP = ((0.05, 0.05, 0.05), 0.0, 0.8)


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


def ring(radius, thickness, facing, rings=32, sides=10):
    """A round ring about the origin, its hole facing along facing."""
    helper = (1, 0, 0) if abs(facing[0]) < 0.9 else (0, 1, 0)
    side = cross(facing, helper)
    side = [s / math.sqrt(sum(v * v for v in side)) for s in side]
    other = cross(facing, side)
    points, normals, triangles = [], [], []
    for step in range(rings + 1):
        around = 2 * math.pi * step / rings
        out = [side[i] * math.cos(around) + other[i] * math.sin(around) for i in range(3)]
        for turn in range(sides + 1):
            angle = 2 * math.pi * turn / sides
            normal = [out[i] * math.cos(angle) + facing[i] * math.sin(angle) for i in range(3)]
            points.append(tuple(out[i] * radius + normal[i] * thickness for i in range(3)))
            normals.append(tuple(normal))
    for step in range(rings):
        for turn in range(sides):
            a = step * (sides + 1) + turn
            b = a + sides + 1
            triangles += [a, b, a + 1, a + 1, b, b + 1]
    return points, normals, triangles


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def moved(shape, offset):
    points, normals, triangles = shape
    return [tuple(p[i] - offset[i] for i in range(3)) for p in points], normals, triangles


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
        "asset": {"version": "2.0", "generator": "make_kart.py"},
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


def column_axis():
    axis = [STEERING_WHEEL[i] - COLUMN_FOOT[i] for i in range(3)]
    length = math.sqrt(sum(a * a for a in axis))
    return [a / length for a in axis]


def body():
    lean = BACKREST_LEAN_DEGREES
    backrest_bottom = (0.0, CUSHION_TOP, SEAT_BACK_Z - 0.04)
    backrest_middle = rotated_x((0.0, 0.31, 0.0), -lean)
    frame = [
        box((0, FLOOR_TOP - 0.02, -0.05), (0.9, 0.04, 1.8)),
        tube((0.45, FLOOR_TOP + 0.04, -0.95), (0.45, FLOOR_TOP + 0.04, 0.85), 0.025),
        tube((-0.45, FLOOR_TOP + 0.04, -0.95), (-0.45, FLOOR_TOP + 0.04, 0.85), 0.025),
        tube((0.45, FLOOR_TOP + 0.04, 0.85), (-0.45, FLOOR_TOP + 0.04, 0.85), 0.025),
        tube((0.4, FLOOR_TOP, -0.78), (0.4, 1.3, -0.82), 0.025),
        tube((-0.4, FLOOR_TOP, -0.78), (-0.4, 1.3, -0.82), 0.025),
        tube((0.4, 1.3, -0.82), (-0.4, 1.3, -0.82), 0.025),
        tube(COLUMN_FOOT, [STEERING_WHEEL[i] - column_axis()[i] * 0.04 for i in range(3)], 0.02),
        box((0, CUSHION_TOP - 0.08, (SEAT_BACK_Z - 0.14) / 2), (0.4, 0.04, 0.3)),
    ]
    seat = [
        box((0, CUSHION_TOP - 0.04, (SEAT_BACK_Z - 0.14) / 2), (0.46, 0.08, abs(SEAT_BACK_Z) - 0.14)),
        box(tuple(backrest_bottom[i] + backrest_middle[i] for i in range(3)), (0.46, 0.62, 0.08), lean),
    ]
    pedals = [box((side * 0.12, FLOOR_TOP + 0.08, 0.26), (0.08, 0.15, 0.025), -45) for side in (1, -1)]
    return [("frame", [(FRAME, frame), (SEAT, seat), (PEDAL, pedals)]), ("nose", nose()), ("engine", engine())]


def nose():
    """The nose: a bar across the front and two struts up to the middle."""
    bar = [
        tube((0.45, FLOOR_TOP + 0.1, 0.9), (-0.45, FLOOR_TOP + 0.1, 0.9), 0.03),
        tube((0.45, FLOOR_TOP + 0.04, 0.85), (0.0, 0.62, 0.62), 0.02),
        tube((-0.45, FLOOR_TOP + 0.04, 0.85), (0.0, 0.62, 0.62), 0.02),
    ]
    plate = [box((0.0, 0.5, 0.74), (0.3, 0.2, 0.02), 50)]
    return [(FRAME, bar), (SEAT, plate)]


def engine():
    """The engine behind the seat, with its exhaust."""
    block = [box((0, FLOOR_TOP + 0.15, -0.88), (0.5, 0.3, 0.14))]
    pipe = [tube((0.18, FLOOR_TOP + 0.2, -0.95), (0.18, FLOOR_TOP + 0.24, -1.1), 0.03)]
    return [(FRAME, block), (HUB, pipe)]


def piece(parts, point):
    """A part on its own, with its origin on its point, for the piece that falls off."""
    return [(look, [moved(shape, point) for shape in shapes]) for look, shapes in parts]


def wheel():
    half = WHEEL_WIDTH / 2
    tyre = tube((-half, 0, 0), (half, 0, 0), WHEEL_RADIUS, 24)
    hubs = [tube((side * half, 0, 0), (side * (half + 0.01), 0, 0), WHEEL_RADIUS * 0.55, 16) for side in (1, -1)]
    return [(TYRE, [tyre]), (HUB, hubs)]


def steering_wheel():
    facing = column_axis()
    spokes = [tube((0, 0, 0), ring_point(facing, angle), 0.012) for angle in (90, 210, 330)]
    return [(GRIP, [ring(STEERING_RADIUS, 0.018, facing)]), (FRAME, spokes + [tube((0, 0, 0), [-a * 0.04 for a in facing], 0.03)])]


def ring_point(facing, degrees):
    helper = (1, 0, 0)
    side = cross(facing, helper)
    side = [s / math.sqrt(sum(v * v for v in side)) for s in side]
    other = cross(facing, side)
    angle = math.radians(degrees)
    return [(side[i] * math.cos(angle) + other[i] * math.sin(angle)) * STEERING_RADIUS for i in range(3)]


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else "assets/models"
    os.makedirs(folder, exist_ok=True)
    write_glb(os.path.join(folder, "kart.glb"), body())
    write_glb(os.path.join(folder, "kart_wheel.glb"), [("wheel", wheel())])
    write_glb(os.path.join(folder, "kart_steering_wheel.glb"), [("steering_wheel", steering_wheel())])
    write_glb(os.path.join(folder, "kart_nose.glb"), [("nose", piece(nose(), NOSE_POINT))])
    write_glb(os.path.join(folder, "kart_engine.glb"), [("engine", piece(engine(), ENGINE_POINT))])
    print("steering_axis =", [round(a, 4) for a in column_axis()])
