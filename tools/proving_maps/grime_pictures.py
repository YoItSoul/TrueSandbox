"""Makes the grime pictures that aren't downloaded: dirt along the foot of a wall and oil stains.

Each is a grid of shades, white where it leaves the floor alone and darker where it stains it,
with row 0 at the bottom (Blender's order). Only numpy, so it runs inside Blender or out.
"""

import numpy

EDGE_SIZE = (128, 512)
OIL_SIZE = 512


def blurred(values, reach_up, reach_across, wrap=False):
    """A box blur, run twice so it comes out soft. wrap blurs across the left and right edges,
    for pictures that repeat side by side."""
    for _ in range(2):
        for axis, reach in ((0, reach_up), (1, reach_across)):
            padding = [(0, 0), (0, 0)]
            padding[axis] = (reach + 1, reach)
            mode = "wrap" if wrap and axis == 1 else "edge"
            total = numpy.cumsum(numpy.pad(values, padding, mode=mode), axis=axis)
            later = numpy.take(total, range(2 * reach + 1, total.shape[axis]), axis=axis)
            earlier = numpy.take(total, range(0, total.shape[axis] - 2 * reach - 1), axis=axis)
            values = (later - earlier) / (2 * reach + 1)
    return values


def noise(shape, reach, seed, wrap=False):
    """Soft random blotches between 0 and 1."""
    field = blurred(numpy.random.default_rng(seed).random(shape), reach, reach, wrap)
    low, high = float(field.min()), float(field.max())
    return (field - low) / max(high - low, 1e-6)


def edge_picture(strength):
    """Dirt gathered where the floor meets the wall: darkest at the wall (row 0), gone by the
    far edge, uneven along it. Repeats side by side."""
    height, width = EDGE_SIZE
    away = numpy.linspace(0.0, 1.0, height)[:, None]
    patches = noise(EDGE_SIZE, 24, 7, wrap=True)
    specks = noise(EDGE_SIZE, 2, 11, wrap=True)
    darkness = strength * (1.0 - away) ** 2 * (0.45 + 0.4 * patches + 0.15 * specks)
    return numpy.clip(1.0 - darkness, 0.0, 1.0)


def lobed_edge(angle, variant):
    """How far a blot reaches in each direction: a ring bent by a few random waves."""
    rng = numpy.random.default_rng(400 + variant)
    reach = numpy.full_like(angle, 0.5)
    for waves in range(2, 9):
        reach += rng.uniform(0.02, 0.07) / waves ** 0.7 * numpy.sin(waves * angle + rng.uniform(0, 6.3))
    return reach


def oil_picture(variant, strength):
    """An oil stain: a blot with a lobed, ragged edge, a few drips beside it, and a lighter
    middle where it soaked in."""
    across = numpy.linspace(-1.0, 1.0, OIL_SIZE)
    x, y = numpy.meshgrid(across, across)
    distance, angle = numpy.hypot(x, y), numpy.arctan2(y, x)
    ragged = noise((OIL_SIZE, OIL_SIZE), 6, 100 + variant)
    edge = lobed_edge(angle, variant) * (0.9 + 0.2 * ragged)
    blot = numpy.clip((edge - distance) / 0.18, 0.0, 1.0) ** 0.7
    drips = noise((OIL_SIZE, OIL_SIZE), 8, 300 + variant)
    spatter = numpy.clip((drips - 0.8) / 0.04, 0.0, 1.0) * numpy.clip((1.0 - distance) * 2.0, 0.0, 1.0)
    grain = noise((OIL_SIZE, OIL_SIZE), 3, 200 + variant)
    soaked = 0.55 + 0.25 * grain + 0.2 * numpy.clip(distance / edge, 0.0, 1.0)
    darkness = strength * numpy.maximum(blot * soaked, 0.6 * spatter)
    return numpy.clip(1.0 - darkness, 0.0, 1.0)


def paint_wear(length_pixels, width_pixels, seed):
    """Where worn paint is still there (1) or has flaked off (0), repeating along its length."""
    patches = noise((width_pixels, length_pixels), 10, seed, wrap=True)
    specks = noise((width_pixels, length_pixels), 1, seed + 1, wrap=True)
    return ((0.55 * patches + 0.45 * specks) > 0.32).astype(numpy.float32)
