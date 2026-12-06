"""Draws base/true's barrel fire: a 4 by 4 flipbook of a flickering flame (assets/effects/barrel_fire.webp).

Each frame is a flame shape, wide at the bottom and licking up to a point, whose sides and tip sway
a little differently from frame to frame, so played in a loop it flickers. Its middle is pale
yellow, its body orange, its edges deep red, fading out at the top and sides. It's drawn for
additive blending, so black is see-through.

    python base/true/source/make_barrel_fire.py
"""

import math
import random
from pathlib import Path

from PIL import Image

FRAME = 128
COLUMNS = ROWS = 4
OUT = Path(__file__).parents[1] / "assets" / "effects" / "barrel_fire.webp"


def color_at(heat: float) -> tuple[int, int, int]:
    """Black, deep red, orange, pale yellow, as heat goes from 0 to 1."""
    stops = [(0.0, (0, 0, 0)), (0.35, (140, 20, 0)), (0.65, (255, 110, 10)), (1.0, (255, 235, 150))]
    for (low, low_color), (high, high_color) in zip(stops, stops[1:]):
        if heat <= high:
            share = (heat - low) / (high - low)
            return tuple(int(a + (b - a) * share) for a, b in zip(low_color, high_color))
    return stops[-1][1]


def frame(seed: int) -> Image.Image:
    rng = random.Random(seed)
    sway = [rng.uniform(-0.08, 0.08) for _ in range(3)]
    tall = rng.uniform(0.85, 1.0)
    image = Image.new("RGB", (FRAME, FRAME))
    pixels = image.load()
    for y in range(FRAME):
        up = 1 - y / (FRAME - 1)
        if up > tall:
            continue
        rise = up / tall
        width = 0.36 * (1 - rise) ** 0.7 * (1 + 0.15 * math.sin(rise * 9 + seed))
        middle = 0.5 + sum(s * math.sin(rise * (3 + i * 2) + seed) for i, s in enumerate(sway)) * rise
        for x in range(FRAME):
            across = abs(x / (FRAME - 1) - middle)
            if across > width:
                continue
            inside = 1 - across / max(width, 1e-3)
            heat = inside ** 0.8 * (1 - rise) ** 0.5
            pixels[x, y] = color_at(min(1.0, heat * 1.2))
    return image


def main():
    sheet = Image.new("RGB", (FRAME * COLUMNS, FRAME * ROWS))
    for index in range(COLUMNS * ROWS):
        sheet.paste(frame(index), ((index % COLUMNS) * FRAME, (index // COLUMNS) * FRAME))
    sheet.save(OUT, "WEBP", quality=90)
    print(f"Wrote {OUT}")


if __name__ == "__main__":
    main()
