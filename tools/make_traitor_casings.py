"""Builds Traitor's spent casings: a pistol casing, a rifle casing and a shotgun shell.

Run with Python 3 (numpy, no Blender):

    python tools/make_traitor_casings.py base/traitor/assets

Writes models/casing_pistol.glb, casing_rifle.glb and casing_shell.glb and adds their entries to
models.toml. Each lies on its side along x, resting on the floor, with its middle at the origin's
x and z and its lowest point at y 0, at SCALE times true size. Plain metal and plastic: no lettering
or stamps.
"""

import json
import math
import struct
import sys
from pathlib import Path

import numpy

SIDES = 14
# Real casings are hard to spot from standing height; these are a little larger, to be found.
SCALE = 1.6
BRASS = ([0.78, 0.60, 0.26, 1.0], 1.0, 0.32)
HULL = ([0.55, 0.07, 0.05, 1.0], 0.0, 0.6)

# Each casing: its parts as (material, [(x, radius), ...]) profiles along its length, in meters.
CASINGS = {
    "casing_pistol": [(BRASS, [(-0.0095, 0.0049), (0.0095, 0.0048)])],
    "casing_rifle": [(BRASS, [(-0.0195, 0.0056), (0.0085, 0.0054), (0.0125, 0.0040), (0.0195, 0.0040)])],
    "casing_shell": [
        (BRASS, [(-0.0300, 0.0108), (-0.0140, 0.0108)]),
        (HULL, [(-0.0140, 0.0102), (0.0300, 0.0102)]),
    ],
}


def turned(x, radius, angle, lift):
    return [x, lift + radius * math.cos(angle), radius * math.sin(angle)]


def part_mesh(profile, lift):
    """A closed tube along x through the profile's (x, radius) rings: sides, and a cap at each end."""
    positions, normals, indices = [], [], []
    for (x0, r0), (x1, r1) in zip(profile, profile[1:]):
        slope = (r0 - r1) / max(x1 - x0, 1e-6)
        start = len(positions)
        for step in range(SIDES + 1):
            angle = step / SIDES * math.tau
            out = numpy.array([slope, math.cos(angle), math.sin(angle)])
            out = list(out / numpy.linalg.norm(out))
            positions += [turned(x0, r0, angle, lift), turned(x1, r1, angle, lift)]
            normals += [out, out]
        for step in range(SIDES):
            a, b, c, d = start + step * 2, start + step * 2 + 1, start + step * 2 + 2, start + step * 2 + 3
            indices += [a, c, b, b, c, d]
    for (x, radius), facing in ((profile[0], -1.0), (profile[-1], 1.0)):
        middle = len(positions)
        positions.append([x, lift, 0.0])
        normals.append([facing, 0.0, 0.0])
        for step in range(SIDES):
            angle = step / SIDES * math.tau
            positions.append(turned(x, radius, angle, lift))
            normals.append([facing, 0.0, 0.0])
        for step in range(SIDES):
            a, b = middle + 1 + step, middle + 1 + (step + 1) % SIDES
            indices += [middle, b, a] if facing > 0 else [middle, a, b]
    return numpy.array(positions, numpy.float32), numpy.array(normals, numpy.float32), numpy.array(indices, numpy.uint16)


def casing_glb(parts):
    lift = max(radius for _, profile in parts for _, radius in profile)
    blobs, views, accessors, primitives, materials = [], [], [], [], []
    offset = 0

    def add_blob(data, target):
        nonlocal offset
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(data), "target": target})
        blobs.append(data + b"\0" * ((4 - len(data) % 4) % 4))
        offset += len(blobs[-1])
        return len(views) - 1

    for (color, metallic, roughness), profile in parts:
        positions, normals, indices = part_mesh(profile, lift)
        first = len(accessors)
        accessors.append({"bufferView": add_blob(positions.tobytes(), 34962), "componentType": 5126, "count": len(positions),
                          "type": "VEC3", "min": positions.min(axis=0).tolist(), "max": positions.max(axis=0).tolist()})
        accessors.append({"bufferView": add_blob(normals.tobytes(), 34962), "componentType": 5126, "count": len(normals), "type": "VEC3"})
        accessors.append({"bufferView": add_blob(indices.tobytes(), 34963), "componentType": 5123, "count": len(indices), "type": "SCALAR"})
        materials.append({"pbrMetallicRoughness": {"baseColorFactor": color, "metallicFactor": metallic, "roughnessFactor": roughness}})
        primitives.append({"attributes": {"POSITION": first, "NORMAL": first + 1}, "indices": first + 2, "material": len(materials) - 1})
    binary = b"".join(blobs)
    gltf = {
        "asset": {"version": "2.0", "generator": "make_traitor_casings.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": "casing"}],
        "meshes": [{"primitives": primitives}],
        "materials": materials,
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(binary)}],
    }
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * ((4 - len(text) % 4) % 4)
    total = 12 + 8 + len(text) + 8 + len(binary)
    return (struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(text), 0x4E4F534A) + text
            + struct.pack("<II", len(binary), 0x004E4942) + binary)


def main():
    if len(sys.argv) < 2:
        raise SystemExit("Give the mod's assets folder, like base/traitor/assets")
    assets = Path(sys.argv[1])
    entries = []
    for name, parts in CASINGS.items():
        scaled = [(look, [(x * SCALE, radius * SCALE) for x, radius in profile]) for look, profile in parts]
        (assets / "models" / f"{name}.glb").write_bytes(casing_glb(scaled))
        entries.append(f'[[model]]\nname = "{name}"\nsurface = "metal"\nfile = "models/{name}.glb"\ncollision = "none"\nmass = 0.01\n')
    manifest = assets / "models.toml"
    kept = [block for block in manifest.read_text(encoding="utf-8").split("[[model]]") if block.strip() and 'name = "casing_' not in block]
    manifest.write_text("".join("[[model]]" + block for block in kept).rstrip() + "\n\n" + "\n".join(entries), encoding="utf-8", newline="\n")
    print(f"Wrote {len(entries)} casings")


if __name__ == "__main__":
    main()
