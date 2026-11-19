"""Makes the missile trail's smoke puffs: 16 different puffs in a 4 by 4 grid, and their bumps.

    python modding/base/drones/source/make_smoke_puffs.py

Each puff is soft, lumpy noise inside a round falloff, so no two look alike and none has a hard
edge. The bump picture is worked out from how thick the smoke is, so light from the sun picks
out the lumps. Writes assets/effects/smoke_puffs.png, smoke_puffs_normal.png, and motor_glow.png (the motor's glow).
"""

import pathlib

import numpy
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[1] / "assets" / "effects"
CELL = 128
GRID = 4
OCTAVES = 5


def smooth_noise(size, cells, random):
    """Value noise: random values on a coarse grid, smoothly blended up to full size."""
    coarse = random.random((cells + 1, cells + 1))
    steps = numpy.linspace(0, cells, size, endpoint=False)
    low = steps.astype(int)
    blend = steps - low
    blend = blend * blend * (3 - 2 * blend)
    rows_low, cols_low = numpy.meshgrid(low, low, indexing="ij")
    rows_blend, cols_blend = numpy.meshgrid(blend, blend, indexing="ij")
    top = coarse[rows_low, cols_low] * (1 - cols_blend) + coarse[rows_low, cols_low + 1] * cols_blend
    bottom = coarse[rows_low + 1, cols_low] * (1 - cols_blend) + coarse[rows_low + 1, cols_low + 1] * cols_blend
    return top * (1 - rows_blend) + bottom * rows_blend


def lumpy(size, random, first=4):
    total = numpy.zeros((size, size))
    weight = 1.0
    for octave in range(OCTAVES):
        total += smooth_noise(size, first * 2 ** octave, random) * weight
        weight *= 0.5
    return total / (2 - 2 ** (1 - OCTAVES))


def warped(size, random):
    """Noise read through other noise, which curls it into billows."""
    base = lumpy(size, random)
    shift_rows = ((lumpy(size, random, 2) - 0.5) * size * 0.18).astype(int)
    shift_cols = ((lumpy(size, random, 2) - 0.5) * size * 0.18).astype(int)
    rows, cols = numpy.mgrid[0:size, 0:size]
    return base[numpy.clip(rows + shift_rows, 0, size - 1), numpy.clip(cols + shift_cols, 0, size - 1)]


def puff(random):
    """Billowy noise, cut away more and more toward the edge, so the outline is lumpy."""
    middle = (CELL - 1) / 2
    rows, cols = numpy.mgrid[0:CELL, 0:CELL]
    distance = numpy.hypot(rows - middle, cols - middle) / middle
    billows = warped(CELL, random)
    cut = 0.25 + 0.75 * numpy.clip(distance / 0.95, 0, 1) ** 1.6
    density = numpy.clip((billows - cut + 0.32) * 2.6, 0, 1)
    inside = numpy.clip((1 - distance) / 0.12, 0, 1)
    return density ** 1.2 * inside


def normals_of(density):
    down, across = numpy.gradient(density * 6)
    normal = numpy.dstack((-across, down, numpy.ones_like(density)))
    normal /= numpy.linalg.norm(normal, axis=2, keepdims=True)
    return ((normal * 0.5 + 0.5) * 255).astype(numpy.uint8)


def glow():
    """The rocket motor's glow: brightest in the middle, fading smoothly to nothing at the edge."""
    size = 64
    middle = (size - 1) / 2
    rows, cols = numpy.mgrid[0:size, 0:size]
    distance = numpy.clip(numpy.hypot(rows - middle, cols - middle) / middle, 0, 1)
    strength = (1 - distance) ** 2.2
    return numpy.dstack([numpy.full((size, size), 255.0)] * 3 + [strength * 255]).astype(numpy.uint8)


def main():
    random = numpy.random.default_rng(7)
    size = CELL * GRID
    color = numpy.zeros((size, size, 4), dtype=numpy.uint8)
    bumps = numpy.zeros((size, size, 3), dtype=numpy.uint8)
    for index in range(GRID * GRID):
        row, col = divmod(index, GRID)
        density = puff(random)
        shade = 0.82 + 0.18 * density
        cell = (slice(row * CELL, (row + 1) * CELL), slice(col * CELL, (col + 1) * CELL))
        color[cell] = numpy.dstack([shade * 255] * 3 + [density * 255]).astype(numpy.uint8)
        bumps[cell] = normals_of(density)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(color, "RGBA").save(OUT / "smoke_puffs.png")
    Image.fromarray(bumps, "RGB").save(OUT / "smoke_puffs_normal.png")
    Image.fromarray(glow(), "RGBA").save(OUT / "motor_glow.png")
    print(f"PUFFS {OUT}")


main()
