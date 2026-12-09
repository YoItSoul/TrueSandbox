"""Builds Traitor's blood: flat splatter models in a few sizes, each a square with a splatter picture.

Run with Python 3 (numpy and Pillow, no Blender):

    python tools/make_traitor_blood.py base/traitor/assets

Writes models/blood_<size>_<look>.glb and adds their entries to models.toml. A splatter is a dark,
uneven pool with drops thrown round it: no two looks alike, and each is turned at random when laid
down. The square lies flat on the floor a few millimetres up, facing up, with its middle at the
origin. Nothing on it is lettered.
"""

import io
import json
import math
import random
import struct
import sys
from pathlib import Path

import numpy
from PIL import Image, ImageFilter

PIXELS = 256
LOOKS = 3
# The side of each square, in meters, by size.
SIZES = {"drop": 0.16, "small": 0.4, "medium": 0.75, "large": 1.2}
LIFT = 0.004
# Dark, slightly brown red: fresh blood on a floor, not paint.
DEEP = numpy.array([0.32, 0.012, 0.014])
EDGE = numpy.array([0.46, 0.035, 0.028])


def blob_mask(size, rng):
    """A pool with an uneven edge, drops thrown out from it, and a streak or two."""
    yy, xx = numpy.mgrid[0:size, 0:size]
    middle = size / 2
    dx, dy = xx - middle, yy - middle
    radius = numpy.hypot(dx, dy)
    angle = numpy.arctan2(dy, dx)
    base = size * 0.22
    wobble = numpy.zeros_like(angle)
    for lobe in range(2, 9):
        wobble += rng.uniform(0.02, 0.09) / math.sqrt(lobe) * numpy.sin(lobe * angle + rng.uniform(0, math.tau))
    mask = (radius < base * (1 + wobble)).astype(numpy.float32)
    for _ in range(rng.randint(7, 13)):
        direction = rng.uniform(0, math.tau)
        reach = base * rng.uniform(1.05, 1.9)
        drop = size * rng.uniform(0.008, 0.035) * (1.9 - reach / base) ** 0.7
        cx, cy = middle + math.cos(direction) * reach, middle + math.sin(direction) * reach
        mask = numpy.maximum(mask, (numpy.hypot(xx - cx, yy - cy) < drop).astype(numpy.float32))
    for _ in range(rng.randint(1, 3)):
        direction = rng.uniform(0, math.tau)
        for step in numpy.linspace(0.8, 1.5, 14):
            cx, cy = middle + math.cos(direction) * base * step, middle + math.sin(direction) * base * step
            width = size * 0.022 * (1.6 - step)
            mask = numpy.maximum(mask, (numpy.hypot(xx - cx, yy - cy) < max(width, 1.0)).astype(numpy.float32))
    return mask, radius / (base * 1.2)


def splatter_png(rng):
    mask, distance = blob_mask(PIXELS, rng)
    soft = numpy.asarray(Image.fromarray((mask * 255).astype(numpy.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0
    near_edge = numpy.clip(distance, 0, 1)[..., None]
    grain = rng.uniform(0.9, 1.1) * (1 + 0.08 * numpy.random.default_rng(rng.randint(0, 10_000)).standard_normal((PIXELS, PIXELS, 1)))
    color = (DEEP * (1 - near_edge) + EDGE * near_edge) * grain
    rgba = numpy.dstack([numpy.clip(color, 0, 1), soft * 0.94])
    picture = Image.fromarray((rgba * 255).astype(numpy.uint8), "RGBA")
    data = io.BytesIO()
    picture.save(data, "PNG", optimize=True)
    return data.getvalue()


def square_glb(side, png):
    half = side / 2
    positions = numpy.array([[-half, LIFT, -half], [half, LIFT, -half], [half, LIFT, half], [-half, LIFT, half]], numpy.float32)
    normals = numpy.array([[0, 1, 0]] * 4, numpy.float32)
    uvs = numpy.array([[0, 0], [1, 0], [1, 1], [0, 1]], numpy.float32)
    indices = numpy.array([0, 2, 1, 0, 3, 2], numpy.uint16)
    blobs = [positions.tobytes(), normals.tobytes(), uvs.tobytes(), indices.tobytes() + b"\0\0", png]
    views, offset = [], 0
    for blob in blobs:
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(blob)})
        offset += (len(blob) + 3) // 4 * 4
    views[3]["byteLength"] = indices.nbytes
    binary = b"".join(blob + b"\0" * ((4 - len(blob) % 4) % 4) for blob in blobs)
    gltf = {
        "asset": {"version": "2.0", "generator": "make_traitor_blood.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": "blood"}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{
            "name": "blood",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.3},
            "alphaMode": "BLEND",
        }],
        "textures": [{"source": 0}],
        "images": [{"bufferView": 4, "mimeType": "image/png"}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": 4, "type": "VEC3", "min": [-half, LIFT, -half], "max": [half, LIFT, half]},
            {"bufferView": 1, "componentType": 5126, "count": 4, "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": 4, "type": "VEC2"},
            {"bufferView": 3, "componentType": 5123, "count": 6, "type": "SCALAR"},
        ],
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
    rng = random.Random(7)
    looks = [splatter_png(rng) for _ in range(LOOKS)]
    entries = []
    for size, side in SIZES.items():
        for look, png in enumerate(looks, 1):
            name = f"blood_{size}_{look}"
            (assets / "models" / f"{name}.glb").write_bytes(square_glb(side, png))
            entries.append(f'[[model]]\nname = "{name}"\nsurface = "flesh"\nfile = "models/{name}.glb"\ncollision = "none"\nmass = 0.1\n')
    manifest = assets / "models.toml"
    kept = [block for block in manifest.read_text(encoding="utf-8").split("[[model]]") if block.strip() and 'name = "blood_' not in block]
    manifest.write_text("".join("[[model]]" + block for block in kept).rstrip() + "\n\n" + "\n".join(entries), encoding="utf-8", newline="\n")
    print(f"Wrote {len(entries)} blood models")


if __name__ == "__main__":
    main()
