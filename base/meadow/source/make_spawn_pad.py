"""Builds the Meadow's spawn pad: assets/models/spawn_pad.glb.

A slab of light concrete 10 by 10 m in the flat middle, where players start. The field in the
middle is scored with a light square grid, a line every meter, and a smooth band of plain concrete
runs round it, its outer edge rounded down into the grass. The concrete is the True mod's own
concrete_floor_worn_001 (Poly Haven, CC0), made lighter. The grid is drawn into a one-meter tile
of it, so the lines stay sharp up close.

    python make_spawn_pad.py

Needs numpy and Pillow.
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image

from make_meadow import PAD_HALF, Buffer, jpeg, write_file

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "models" / "spawn_pad.glb"
CONCRETE = HERE.parents[1] / "true" / "assets" / "textures" / "concrete_floor_worn_001"

TOP = 0.06
BOTTOM = -0.4
BORDER = 0.5
ROUND = 0.1
ROUND_STEPS = 6
BORDER_TILE = 2.0
LIGHTER = 1.7
TILE_PIXELS = 1024
LINE_PIXELS = 10
LINE_LIGHT = 1.3


def concrete(suffix: str, mode: str) -> Image.Image:
    return Image.open(f"{CONCRETE}{suffix}.webp").convert(mode)


def lighter(picture: Image.Image) -> Image.Image:
    pixels = np.asarray(picture, dtype=np.float32) * LIGHTER
    return Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8))


def grid_tile(picture: Image.Image) -> Image.Image:
    """A meter of concrete with half a light line along each edge, so tiles meet in whole lines."""
    tile = np.asarray(lighter(picture).crop((0, 0, TILE_PIXELS, TILE_PIXELS)), dtype=np.float32)
    edge = np.minimum(np.arange(TILE_PIXELS), np.arange(TILE_PIXELS)[::-1]).astype(np.float32)
    line = np.clip((LINE_PIXELS / 2 + 1.5 - edge) / 3.0, 0.0, 1.0)
    lines = np.maximum(line[:, None], line[None, :])
    tile = tile * (1 + (LINE_LIGHT - 1) * lines[..., None])
    return Image.fromarray(np.clip(tile, 0, 255).astype(np.uint8))


def pictures() -> list[bytes]:
    color, normal, packed = concrete("", "RGB"), concrete("_normal", "RGB"), concrete("_arm", "RGB")
    half = (TILE_PIXELS, TILE_PIXELS)
    return [
        jpeg(grid_tile(color), 90),
        jpeg(normal.crop((0, 0, TILE_PIXELS, TILE_PIXELS)), 90),
        jpeg(packed.crop((0, 0, TILE_PIXELS, TILE_PIXELS)).resize((512, 512), Image.LANCZOS), 88),
        jpeg(lighter(color).resize(half, Image.LANCZOS), 88),
        jpeg(normal.resize(half, Image.LANCZOS), 90),
        jpeg(packed.resize((512, 512), Image.LANCZOS), 88),
    ]


class Mesh:
    def __init__(self):
        self.positions, self.normals, self.uvs, self.triangles = [], [], [], []

    def quad(self, corners, normals, uvs):
        first = len(self.positions)
        self.positions += corners
        self.normals += normals
        self.uvs += uvs
        self.triangles += [first, first + 1, first + 2, first, first + 2, first + 3]

    def arrays(self):
        floats = lambda rows: np.array(rows, dtype=np.float32)  # noqa: E731
        return floats(self.positions), floats(self.normals), floats(self.uvs), np.array(self.triangles, dtype=np.uint16)


def field() -> Mesh:
    """The grid: one meter of the tile to a meter, with lines on the half meters so the field's
    edges and middle line up with them."""
    h = PAD_HALF - BORDER
    mesh = Mesh()
    corners = [(-h, TOP, -h), (-h, TOP, h), (h, TOP, h), (h, TOP, -h)]
    mesh.quad(corners, [(0, 1, 0)] * 4, [(x + 0.5, z + 0.5) for x, _, z in corners])
    return mesh


def profile() -> list[tuple[float, float, float, float]]:
    """The border's cross-section from its inner edge out: (distance in from the pad's outer edge,
    height, and the normal's outward and upward parts)."""
    points = [(BORDER, TOP, 0.0, 1.0), (ROUND, TOP, 0.0, 1.0)]
    for step in range(1, ROUND_STEPS + 1):
        angle = math.pi / 2 * step / ROUND_STEPS
        points.append((ROUND - ROUND * math.sin(angle), TOP - ROUND + ROUND * math.cos(angle), math.sin(angle), math.cos(angle)))
    points.append((0.0, BOTTOM, 1.0, 0.0))
    return points


def border() -> Mesh:
    """The band round the field, each side its own strip, mitred at the corners."""
    mesh = Mesh()
    points = profile()
    across = [0.0]
    for (d0, y0, _, _), (d1, y1, _, _) in zip(points, points[1:]):
        across.append(across[-1] + math.hypot(d1 - d0, y1 - y0))
    for side in range(4):
        angle = math.pi / 2 * side
        out = np.array([math.cos(angle), 0.0, math.sin(angle)])
        along = np.array([-math.sin(angle), 0.0, math.cos(angle)])
        for at in range(len(points) - 1):
            ring = []
            for d, y, outward, up in (points[at], points[at + 1]):
                reach = PAD_HALF - d
                ring.append((out * reach, along * reach, y, out * outward + np.array([0.0, up, 0.0])))
            (o0, a0, y0, n0), (o1, a1, y1, n1) = ring
            corners = [o0 - a0 + [0, y0, 0], o0 + a0 + [0, y0, 0], o1 + a1 + [0, y1, 0], o1 - a1 + [0, y1, 0]]
            v0, v1 = across[at] / BORDER_TILE, across[at + 1] / BORDER_TILE
            spans = [np.dot(corner, along) / BORDER_TILE for corner in corners]
            mesh.quad([tuple(corner) for corner in corners], [tuple(n0), tuple(n0), tuple(n1), tuple(n1)],
                      [(spans[0], v0), (spans[1], v0), (spans[2], v1), (spans[3], v1)])
    return mesh


def primitive(buffer: Buffer, mesh: Mesh, material: int) -> dict:
    positions, normals, uvs, triangles = mesh.arrays()
    return {
        "attributes": {
            "POSITION": buffer.add_accessor(positions, "VEC3", 5126, 34962),
            "NORMAL": buffer.add_accessor(normals, "VEC3", 5126, 34962),
            "TEXCOORD_0": buffer.add_accessor(uvs, "VEC2", 5126, 34962),
        },
        "indices": buffer.add_accessor(triangles, "SCALAR", 5123, 34963),
        "material": material,
    }


def material(name: str, first_texture: int) -> dict:
    return {
        "name": name,
        "pbrMetallicRoughness": {
            "baseColorTexture": {"index": first_texture},
            "metallicRoughnessTexture": {"index": first_texture + 2},
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
        },
        "normalTexture": {"index": first_texture + 1},
    }


def main():
    buffer = Buffer()
    parts = [primitive(buffer, field(), 0), primitive(buffer, border(), 1)]
    images = [{"bufferView": buffer.add_view(picture), "mimeType": "image/jpeg"} for picture in pictures()]
    gltf = {
        "asset": {"version": "2.0", "generator": "make_spawn_pad.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "spawn_pad", "mesh": 0}],
        "meshes": [{"name": "spawn_pad", "primitives": parts}],
        "materials": [material("meadow_pad_grid", 0), material("meadow_pad_border", 3)],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": images,
        "textures": [{"source": at, "sampler": 0} for at in range(len(images))],
    }
    total = write_file(OUT, gltf, buffer)
    print(f"Wrote {OUT}: {sum(len(part) for part in (field().triangles, border().triangles)) // 3} triangles, {total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
