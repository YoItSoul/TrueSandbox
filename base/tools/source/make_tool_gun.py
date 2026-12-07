"""Builds the tool gun, "the caliper": assets/models/tool_gun.glb, and its spawn menu picture,
assets/models/tool_gun_picture.glb.

A builder's instrument, not a gun: a short wedge of a body, a raked grip with a sand band and
trigger, a cream rail along the top with one amber light, and at the front, instead of a barrel,
two flat prongs like an open caliper, with a teal lens between them where the tool's beam comes
from. Nothing on it is written or printed. Its colors are True's Sand & Night.

It's made the way Base's pistol is laid out, so it sits in the pistol hold the same way: its
front toward -Z, its top up (+Y), and the top of its grip at the origin.

    python make_tool_gun.py

Plain Python, no Blender and no pictures: each part is flat-shaded boxes and cylinders in one
color, under 200 triangles in all.
"""

import json
import math
import struct
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "models"

# Where the lens is, for the weapon's muzzlePoint (shared/tools.luau keeps the same numbers).
LENS = (0.0, 0.02, -0.135)


def linear(hex_color: str) -> list[float]:
    """A web color as glTF wants it: linear, not sRGB."""
    channels = [int(hex_color[at : at + 2], 16) / 255 for at in (1, 3, 5)]
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]


# name: (color, roughness, metal, glow)
LOOKS = {
    "night": ("#1C1F27", 0.55, 0.3, 0.0),
    "deep_night": ("#14161C", 0.8, 0.0, 0.0),
    "sand": ("#FFC24B", 0.45, 0.1, 0.0),
    "amber": ("#E8A21C", 0.4, 0.1, 0.6),
    "cream": ("#F4F1EA", 0.5, 0.0, 0.0),
    "teal": ("#1FB5A0", 0.3, 0.0, 3.0),
}


class Mesh:
    def __init__(self):
        self.positions: list[tuple[float, float, float]] = []
        self.normals: list[tuple[float, float, float]] = []
        self.triangles: list[int] = []

    def face(self, corners):
        """A flat face from corners in order round it; its normal comes from their winding."""
        a, b, c = corners[0], corners[1], corners[2]
        u = [b[i] - a[i] for i in range(3)]
        v = [c[i] - a[i] for i in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        length = math.sqrt(sum(x * x for x in n)) or 1.0
        n = tuple(x / length for x in n)
        first = len(self.positions)
        self.positions += [tuple(corner) for corner in corners]
        self.normals += [n] * len(corners)
        for at in range(1, len(corners) - 1):
            self.triangles += [first, first + at, first + at + 1]

    def solid(self, bottom, top):
        """A solid between two rings of corners, each counter-clockwise seen from the top ring's
        side: its two caps and its sides."""
        self.face(list(reversed(bottom)))
        self.face(list(top))
        count = len(bottom)
        for at in range(count):
            nxt = (at + 1) % count
            self.face([bottom[at], bottom[nxt], top[nxt], top[at]])


def turned_x(point, degrees, about):
    """A point turned about the X axis through `about`."""
    angle = math.radians(degrees)
    y, z = point[1] - about[1], point[2] - about[2]
    return (point[0], about[1] + y * math.cos(angle) - z * math.sin(angle), about[2] + y * math.sin(angle) + z * math.cos(angle))


def box(mesh: Mesh, center, size, tilt=0.0, about=None):
    hx, hy, hz = (s / 2 for s in size)
    cx, cy, cz = center
    ring = [(-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)]
    bottom = [(cx + x, cy - hy, cz + z) for x, z in ring]
    top = [(cx + x, cy + hy, cz + z) for x, z in ring]
    if tilt:
        bottom = [turned_x(p, tilt, about or center) for p in bottom]
        top = [turned_x(p, tilt, about or center) for p in top]
    mesh.solid(list(reversed(bottom)), list(reversed(top)))


def wedge(mesh: Mesh, back, front, width, bottom_y, back_top, front_top, chamfer):
    """The body: a block from z=back to z=front that's lower at the front, with its top's long
    edges cut off by `chamfer`."""
    hx = width / 2
    def section(z, top):
        return [(-hx, bottom_y, z), (hx, bottom_y, z), (hx, top - chamfer, z), (hx - chamfer, top, z), (-hx + chamfer, top, z), (-hx, top - chamfer, z)]
    rear, fore = section(back, back_top), section(front, front_top)
    mesh.face(rear)
    mesh.face(list(reversed(fore)))
    for at in range(len(rear)):
        nxt = (at + 1) % len(rear)
        mesh.face([rear[at], fore[at], fore[nxt], rear[nxt]])


def cylinder(mesh: Mesh, center, radius, length, sides=12):
    """A cylinder along Z."""
    cx, cy, cz = center
    ring = [(cx + radius * math.cos(2 * math.pi * k / sides), cy + radius * math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    back = [(x, y, cz + length / 2) for x, y in ring]
    front = [(x, y, cz - length / 2) for x, y in ring]
    mesh.solid(list(reversed(back)), list(reversed(front)))


def parts() -> dict[str, Mesh]:
    meshes = {name: Mesh() for name in LOOKS}
    wedge(meshes["night"], back=0.04, front=-0.12, width=0.042, bottom_y=-0.006, back_top=0.048, front_top=0.036, chamfer=0.008)
    box(meshes["night"], (0.0, 0.021, -0.124), (0.044, 0.034, 0.012))
    box(meshes["deep_night"], (0.0, -0.05, 0.016), (0.032, 0.092, 0.036), tilt=-15, about=(0.0, -0.004, 0.016))
    box(meshes["sand"], (0.0, -0.002, 0.016), (0.044, 0.008, 0.044))
    box(meshes["sand"], (0.0, -0.024, -0.022), (0.009, 0.026, 0.01), tilt=-10)
    box(meshes["cream"], (0.0, 0.051, -0.02), (0.016, 0.008, 0.11))
    box(meshes["amber"], (0.0, 0.056, 0.026), (0.01, 0.006, 0.01))
    for side in (-1, 1):
        box(meshes["cream"], (side * 0.015, 0.021, -0.16), (0.006, 0.026, 0.06))
        box(meshes["amber"], (side * 0.015, 0.021, -0.196), (0.006, 0.026, 0.012))
    cylinder(meshes["teal"], (0.0, 0.021, LENS[2] + 0.006), 0.011, 0.012)
    return meshes


def write_glb(path: Path, name: str, meshes: dict[str, Mesh] | None = None, looks: dict | None = None, prefix: str = "caliper"):
    """Writes the meshes, one material per look, as a .glb. With none given, the caliper's."""
    looks = looks or LOOKS
    meshes = meshes if meshes is not None else parts()
    data = bytearray()
    views, accessors, primitives, materials = [], [], [], []

    def add(raw: bytes, kind: str, component: int, count: int, target: int, bounds=None) -> int:
        while len(data) % 4:
            data.append(0)
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": len(raw), "target": target})
        data.extend(raw)
        accessor = {"bufferView": len(views) - 1, "componentType": component, "count": count, "type": kind}
        if bounds:
            accessor["min"], accessor["max"] = bounds
        accessors.append(accessor)
        return len(accessors) - 1

    for look, mesh in meshes.items():
        color, roughness, metal, glow = looks[look]
        material = {"name": f"{prefix}_{look}", "pbrMetallicRoughness": {"baseColorFactor": linear(color) + [1.0], "metallicFactor": metal, "roughnessFactor": roughness}}
        if glow:
            material["emissiveFactor"] = [c * min(glow, 1.0) for c in linear(color)]
            if glow > 1.0:
                material["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": glow}}
        materials.append(material)
        flat = [c for p in mesh.positions for c in p]
        bounds = ([min(p[i] for p in mesh.positions) for i in range(3)], [max(p[i] for p in mesh.positions) for i in range(3)])
        position = add(struct.pack(f"<{len(flat)}f", *flat), "VEC3", 5126, len(mesh.positions), 34962, bounds)
        normals = [c for n in mesh.normals for c in n]
        normal = add(struct.pack(f"<{len(normals)}f", *normals), "VEC3", 5126, len(mesh.normals), 34962)
        indices = add(struct.pack(f"<{len(mesh.triangles)}H", *mesh.triangles), "SCALAR", 5123, len(mesh.triangles), 34963)
        primitives.append({"attributes": {"POSITION": position, "NORMAL": normal}, "indices": indices, "material": len(materials) - 1})

    gltf = {
        "asset": {"version": "2.0", "generator": Path(__file__).name},
        "extensionsUsed": ["KHR_materials_emissive_strength"],
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": name, "mesh": 0}],
        "meshes": [{"name": name, "primitives": primitives}],
        "materials": materials,
        "bufferViews": views,
        "accessors": accessors,
        "buffers": [{"byteLength": len(data)}],
    }
    text = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    text += b" " * (-len(text) % 4)
    data += b"\0" * (-len(data) % 4)
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(data)))
        out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        out.write(struct.pack("<II", len(data), 0x004E4942) + data)
    triangles = sum(len(mesh.triangles) for mesh in meshes.values()) // 3
    print(f"Wrote {path}: {triangles} triangles")


if __name__ == "__main__":
    write_glb(OUT / "tool_gun.glb", "tool_gun")
    write_glb(OUT / "tool_gun_picture.glb", "tool_gun_picture")
