"""Builds the Meadow's ground: assets/models/meadow.glb.

A grassy plain 240 m across with a flat middle to start in, two hills and a hollow for gradual
slopes, a few bumps to ramp off, and hills rising all round toward the horizon. It's one mesh
with the leafy_grass texture from Poly Haven (CC0) repeated every TILE meters, and soft patches
of lighter and darker green painted on its vertices so the repeats don't show from afar.

    python make_meadow.py <folder with the downloaded textures>

The folder holds Poly Haven's 2K JPGs of leafy_grass (CREDITS.md links them):
leafy_grass_diff_2k.jpg, leafy_grass_nor_gl_2k.jpg, and leafy_grass_rough_2k.jpg.
Needs numpy and Pillow.
"""

import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "models" / "meadow.glb"

TILE = 2.5
# The spawn pad (make_spawn_pad.py) covers 10 by 10 m in the flat middle. The ground has a hole
# there, on whole grid meters, so no grass grows under it.
PAD_HALF = 5.0
SEED = 11

# The grid: every meter in the middle, wider apart further out, where nobody looks closely.
NEAR, NEAR_STEP = 48, 1.0
MIDDLE, FAR = 160, 700


def coordinates() -> np.ndarray:
    near = np.arange(-NEAR, NEAR + NEAR_STEP / 2, NEAR_STEP)
    outward = [NEAR]
    step = NEAR_STEP
    while outward[-1] < FAR:
        step = min(step * 1.12, 40.0) if outward[-1] > MIDDLE else min(step * 1.06, 6.0)
        outward.append(min(outward[-1] + step, FAR))
    outward = np.array(outward[1:])
    return np.concatenate([-outward[::-1], near, outward])


def smoothstep(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def rolling(x, z, rng, waves, longest, shortest, height):
    total = np.zeros_like(x)
    for _ in range(waves):
        angle = rng.uniform(0, np.pi * 2)
        length = rng.uniform(shortest, longest)
        phase = rng.uniform(0, np.pi * 2)
        along = x * np.cos(angle) + z * np.sin(angle)
        total += np.sin(along / length * np.pi * 2 + phase) * height * length / longest
    return total / np.sqrt(waves)


def hill(x, z, at, height, spread):
    return height * np.exp(-((x - at[0]) ** 2 + (z - at[1]) ** 2) / (2 * spread**2))


def bump(x, z, lip, facing_degrees, height, run_up, drop, width):
    """A bump to ramp off: a long gentle run up to the lip, then a short drop behind it."""
    angle = np.radians(facing_degrees)
    forward = np.array([np.sin(angle), np.cos(angle)])
    along = (x - lip[0]) * forward[0] + (z - lip[1]) * forward[1]
    across = (x - lip[0]) * forward[1] - (z - lip[1]) * forward[0]
    rise = smoothstep(-run_up, 0.0, along) ** 1.4
    fall = 1.0 - smoothstep(0.0, drop, along)
    shape = np.where(along < 0, rise, fall)
    sides = 1.0 - smoothstep(width / 2 - 1.5, width / 2 + 1.5, np.abs(across))
    return height * shape * sides


def heights(x, z):
    rng = np.random.default_rng(SEED)
    distance = np.sqrt(x * x + z * z)
    ground = rolling(x, z, rng, 6, 70.0, 25.0, 1.6) + rolling(x, z, rng, 5, 14.0, 6.0, 0.18)
    ground *= smoothstep(10.0, 24.0, distance)
    ground += hill(x, z, (48, -42), 9.0, 17.0)
    ground += hill(x, z, (-55, 30), 6.0, 14.0)
    ground += hill(x, z, (-34, -50), -2.5, 11.0)
    ground += bump(x, z, (16, -16), 150, 1.3, 7.0, 2.5, 5.0)
    ground += bump(x, z, (-18, -12), 200, 1.0, 6.0, 2.0, 4.0)
    ground += bump(x, z, (6, 30), 10, 2.0, 10.0, 3.0, 6.0)
    ground += 34.0 * smoothstep(110.0, 300.0, distance) ** 1.5 * (1.0 + 0.35 * rolling(x, z, rng, 4, 160.0, 90.0, 1.0))
    return ground


# The vertex colors take the ground texture's average color to the grass tufts' average (both
# measured from their pictures), a little darker since massed grass reads darker than one card, so
# where the tufts thin out far away the ground underneath is the
# same green and the grass doesn't stop at a line.
TO_TUFTS = np.array([0.77, 0.88, 0.67])
# Yellower, drier green, and deeper, wetter green, for the patches that read from a hill.
DRIER = np.array([1.18, 1.05, 0.80])
WETTER = np.array([0.82, 0.96, 1.10])


def shading(x, z, normals):
    """Vertex colors that multiply the texture: the tufts' green, in broad drifts of drier and
    wetter grass tens of meters across, smaller patches lighter and darker inside them, and a
    little darker on steep slopes."""
    rng = np.random.default_rng(SEED + 1)
    drifts = np.clip(rolling(x, z, rng, 5, 150.0, 55.0, 1.0) * 0.6 + 0.5, 0.0, 1.0)
    patches = np.clip(rolling(x, z, rng, 7, 40.0, 9.0, 1.0) * 0.5 + 0.5, 0.0, 1.0)
    steep = 1.0 - normals[..., 1]
    light = 0.78 + 0.10 * patches + 0.14 * (drifts - 0.5) - 0.25 * steep
    hue = DRIER * drifts[..., None] + WETTER * (1.0 - drifts[..., None])
    color = TO_TUFTS * hue * light[..., None]
    alpha = np.ones_like(light)
    return np.concatenate([np.clip(color, 0.0, 1.0), alpha[..., None]], axis=-1).astype(np.float32)


def ground_mesh():
    xs = coordinates()
    zs = xs.copy()
    x, z = np.meshgrid(xs, zs, indexing="xy")
    y = heights(x, z)
    slope_z, slope_x = np.gradient(y, zs, xs)
    normals = np.stack([-slope_x, np.ones_like(y), -slope_z], axis=-1)
    normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
    positions = np.stack([x, y, z], axis=-1).astype(np.float32)
    uvs = np.stack([x / TILE, z / TILE], axis=-1).astype(np.float32)
    colors = shading(x, z, normals)
    columns, rows = len(xs), len(zs)
    at = np.arange(rows * columns).reshape(rows, columns)
    a, b = at[:-1, :-1].ravel(), at[:-1, 1:].ravel()
    c, d = at[1:, :-1].ravel(), at[1:, 1:].ravel()
    on_pad = (np.abs(x) <= PAD_HALF + 0.01) & (np.abs(z) <= PAD_HALF + 0.01)
    on_pad = on_pad.ravel()
    kept = ~(on_pad[a] & on_pad[b] & on_pad[c] & on_pad[d])
    a, b, c, d = a[kept], b[kept], c[kept], d[kept]
    triangles = np.stack([a, c, b, b, c, d], axis=-1).reshape(-1).astype(np.uint32)
    flat = lambda array, size: array.reshape(-1, size)  # noqa: E731
    return {
        "POSITION": flat(positions, 3),
        "NORMAL": flat(normals.astype(np.float32), 3),
        "TEXCOORD_0": flat(uvs, 2),
        "COLOR_0": flat(colors, 4),
    }, triangles


def jpeg(image: Image.Image, quality: int) -> bytes:
    out = io.BytesIO()
    image.save(out, "JPEG", quality=quality, optimize=True)
    return out.getvalue()


# leafy_grass is half fallen leaves. Its colors are moved toward a lawn's green, keeping its light
# and dark, so the ground reads as grass from afar.
LAWN = np.array([0.46, 0.80, 0.24])
LAWN_SHARE = 0.6


def greener(picture: Image.Image) -> Image.Image:
    color = np.asarray(picture, dtype=np.float32) / 255.0
    light = color @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    lawn = light[..., None] * LAWN
    mixed = color * (1 - LAWN_SHARE) + lawn * LAWN_SHARE
    return Image.fromarray((np.clip(mixed, 0, 1) * 255).astype(np.uint8))


def textures(folder: Path) -> list[bytes]:
    color = greener(Image.open(folder / "leafy_grass_diff_2k.jpg").convert("RGB"))
    normal = Image.open(folder / "leafy_grass_nor_gl_2k.jpg").convert("RGB")
    rough = Image.open(folder / "leafy_grass_rough_2k.jpg").convert("L").resize((1024, 1024), Image.LANCZOS)
    full = Image.new("L", rough.size, 255)
    none = Image.new("L", rough.size, 0)
    packed = Image.merge("RGB", (full, rough, none))
    return [jpeg(color, 88), jpeg(normal, 90), jpeg(packed, 88)]


class Buffer:
    def __init__(self):
        self.data = bytearray()
        self.views = []
        self.accessors = []

    def add_view(self, raw: bytes, target=None) -> int:
        while len(self.data) % 4:
            self.data.append(0)
        view = {"buffer": 0, "byteOffset": len(self.data), "byteLength": len(raw)}
        if target:
            view["target"] = target
        self.data.extend(raw)
        self.views.append(view)
        return len(self.views) - 1

    def add_accessor(self, array: np.ndarray, kind: str, component: int, target: int) -> int:
        view = self.add_view(array.tobytes(), target)
        accessor = {"bufferView": view, "componentType": component, "count": len(array), "type": kind}
        if kind == "VEC3" and component == 5126:
            accessor["min"] = array.min(axis=0).tolist()
            accessor["max"] = array.max(axis=0).tolist()
        self.accessors.append(accessor)
        return len(self.accessors) - 1


def write_glb(path: Path, texture_folder: Path):
    attributes, triangles = ground_mesh()
    buffer = Buffer()
    kinds = {"POSITION": "VEC3", "NORMAL": "VEC3", "TEXCOORD_0": "VEC2", "COLOR_0": "VEC4"}
    primitive = {
        "attributes": {name: buffer.add_accessor(values, kinds[name], 5126, 34962) for name, values in attributes.items()},
        "indices": buffer.add_accessor(triangles, "SCALAR", 5125, 34963),
        "material": 0,
    }
    images = [{"bufferView": buffer.add_view(picture), "mimeType": "image/jpeg"} for picture in textures(texture_folder)]
    gltf = {
        "asset": {"version": "2.0", "generator": "make_meadow.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "ground", "mesh": 0}],
        "meshes": [{"name": "ground", "primitives": [primitive]}],
        "materials": [
            {
                "name": "meadow_grass",
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": 0},
                    "metallicRoughnessTexture": {"index": 2},
                    "metallicFactor": 0.0,
                    "roughnessFactor": 1.0,
                },
                "normalTexture": {"index": 1},
            }
        ],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": images,
        "textures": [{"source": at, "sampler": 0} for at in range(len(images))],
    }
    total = write_file(path, gltf, buffer)
    print(f"Wrote {path}: {len(triangles) // 3} triangles, {total / 1e6:.1f} MB")


def write_file(path: Path, gltf: dict, buffer: Buffer) -> int:
    """Writes a .glb: the glTF's JSON with the buffer's views and accessors, then the buffer."""
    gltf = {**gltf, "bufferViews": buffer.views, "accessors": buffer.accessors, "buffers": [{"byteLength": len(buffer.data)}]}
    text = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    text += b" " * (-len(text) % 4)
    data = bytes(buffer.data) + b"\0" * (-len(buffer.data) % 4)
    total = 12 + 8 + len(text) + 8 + len(data)
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, total))
        out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        out.write(struct.pack("<II", len(data), 0x004E4942) + data)
    return total


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    write_glb(OUT, Path(sys.argv[1]))
