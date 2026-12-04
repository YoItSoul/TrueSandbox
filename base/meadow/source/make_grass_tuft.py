"""Builds the Meadow's grass tuft: assets/models/grass_tuft.glb.

One clump of grass about 30 cm tall, cut from Poly Haven's grass_medium_01 card sheet (CC0,
CREDITS.md links it), on three upright cards crossed like a star. Each card is made twice, back to
back, with normals pointing up, so both sides catch the light the way the ground under them does.
That's 12 triangles and one 512 by 256 picture, in the ground's green and darker toward the roots.
Each card's second UVs hold its plane's normal (x and z), which the game's grass uses to fade a
card out as it turns edge-on to the camera, where it would show as a thin upright sliver.

    python make_grass_tuft.py <folder with the downloaded textures>

The folder holds grass_medium_01_diff_1k.jpg and grass_medium_01_alpha_1k.jpg. Needs numpy and
Pillow.
"""

import io
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from make_meadow import Buffer, greener, write_file

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "models" / "grass_tuft.glb"

# The big clump on the sheet, in its 1024-pixel pictures.
CLUMP = (208, 756, 504, 904)
CARD_SIZE = (512, 256)
WIDTH, HEIGHT = 0.6, 0.3
CARDS = 3
# The sheet's grass is darker than the ground's, so the tufts are lifted to match it.
BRIGHTER = 1.7


def bled(pixels: np.ndarray, alpha: Image.Image) -> np.ndarray:
    """The blades' colors spread into the clear parts of the picture. Nobody sees them there, but a
    card seen edge-on, or from far off, is drawn from blurred copies of the picture, and with
    black under the clear parts the blades would blur to dark sticks."""
    cover = np.asarray(alpha, dtype=np.float32) / 255.0
    filled = pixels.copy()
    for radius in (2, 8, 32):
        weight = np.asarray(Image.fromarray((cover * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255.0
        spread = np.stack([
            np.asarray(Image.fromarray(np.clip(filled[..., at] * cover, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32)
            for at in range(3)
        ], axis=-1)
        known = weight > 0.15
        guess = spread / np.maximum(weight, 1e-3)[..., None]
        empty = (cover < 0.5) & known
        filled[empty] = guess[empty]
        cover = np.maximum(cover, known.astype(np.float32))
    average = (pixels * (np.asarray(alpha, dtype=np.float32) / 255.0)[..., None]).sum((0, 1)) / max(1.0, np.asarray(alpha, dtype=np.float32).sum() / 255.0)
    filled[cover < 0.5] = average
    return filled


def card_picture(folder: Path) -> bytes:
    color = Image.open(folder / "grass_medium_01_diff_1k.jpg").convert("RGB").crop(CLUMP).resize(CARD_SIZE, Image.LANCZOS)
    alpha = Image.open(folder / "grass_medium_01_alpha_1k.jpg").convert("L").crop(CLUMP).resize(CARD_SIZE, Image.LANCZOS)
    pixels = np.asarray(greener(color), dtype=np.float32) * BRIGHTER
    up = np.linspace(1.0, 0.0, CARD_SIZE[1], dtype=np.float32)
    roots = 0.6 + 0.4 * np.clip(up / 0.4, 0.0, 1.0)
    pixels *= roots[:, None, None]
    card = Image.fromarray(np.clip(bled(pixels, alpha), 0, 255).astype(np.uint8))
    card.putalpha(alpha)
    out = io.BytesIO()
    card.save(out, "PNG", optimize=True)
    return out.getvalue()


def cards():
    positions, uvs, planes, triangles = [], [], [], []
    for at in range(CARDS):
        angle = math.pi * at / CARDS
        side = np.array([math.cos(angle), 0.0, math.sin(angle)]) * WIDTH / 2
        plane = (-math.sin(angle), math.cos(angle))
        corners = [-side, side, side + [0, HEIGHT, 0], -side + [0, HEIGHT, 0]]
        for flipped in (False, True):
            first = len(positions)
            positions += corners
            uvs += [(0, 1), (1, 1), (1, 0), (0, 0)]
            planes += [plane] * 4
            quad = [(0, 1, 2), (0, 2, 3)] if not flipped else [(0, 2, 1), (0, 3, 2)]
            triangles += [first + corner for triangle in quad for corner in triangle]
    positions = np.array(positions, dtype=np.float32)
    normals = np.tile(np.array([0, 1, 0], dtype=np.float32), (len(positions), 1))
    floats = lambda rows: np.array(rows, dtype=np.float32)  # noqa: E731
    return positions, normals, floats(uvs), floats(planes), np.array(triangles, dtype=np.uint16)


def main(folder: Path):
    positions, normals, uvs, planes, triangles = cards()
    buffer = Buffer()
    primitive = {
        "attributes": {
            "POSITION": buffer.add_accessor(positions, "VEC3", 5126, 34962),
            "NORMAL": buffer.add_accessor(normals, "VEC3", 5126, 34962),
            "TEXCOORD_0": buffer.add_accessor(uvs, "VEC2", 5126, 34962),
            "TEXCOORD_1": buffer.add_accessor(planes, "VEC2", 5126, 34962),
        },
        "indices": buffer.add_accessor(triangles, "SCALAR", 5123, 34963),
        "material": 0,
    }
    image = {"bufferView": buffer.add_view(card_picture(folder)), "mimeType": "image/png"}
    gltf = {
        "asset": {"version": "2.0", "generator": "make_grass_tuft.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "grass_tuft", "mesh": 0}],
        "meshes": [{"name": "grass_tuft", "primitives": [primitive]}],
        "materials": [
            {
                "name": "grass_tuft",
                "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.9},
                "alphaMode": "MASK",
                "alphaCutoff": 0.4,
            }
        ],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
        "images": [image],
        "textures": [{"source": 0, "sampler": 0}],
    }
    write_file(OUT, gltf, buffer)
    print(f"Wrote {OUT}: {len(triangles) // 3} triangles")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
