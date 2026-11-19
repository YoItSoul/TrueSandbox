"""Draws the main menu's backdrop: a dark blue evening sky over a
building-block grid floor, with a few crates and a ramp in silhouette.

    python tools/pictures/make_menu_backdrop.py base/main_menu/assets/backdrop.png
"""

import sys

from PIL import Image, ImageDraw, ImageFilter

WIDTH, HEIGHT = 1920, 1080
HORIZON = 640
SKY_TOP = (14, 20, 34)
SKY_HORIZON = (52, 74, 104)
FLOOR_NEAR = (18, 22, 30)
FLOOR_FAR = (36, 46, 62)
GRID = (70, 88, 112)
SILHOUETTE = (10, 13, 19)


def blend(first, second, amount):
    return tuple(int(a + (b - a) * amount) for a, b in zip(first, second))


def draw_sky_and_floor(draw):
    for y in range(HEIGHT):
        if y < HORIZON:
            color = blend(SKY_TOP, SKY_HORIZON, (y / HORIZON) ** 1.6)
        else:
            color = blend(FLOOR_FAR, FLOOR_NEAR, ((y - HORIZON) / (HEIGHT - HORIZON)) ** 0.7)
        draw.line([(0, y), (WIDTH, y)], fill=color)


def draw_grid(draw):
    center = WIDTH / 2
    for column in range(-30, 31):
        far_x = center + column * 40
        near_x = center + column * 420
        draw.line([(far_x, HORIZON), (near_x, HEIGHT)], fill=GRID, width=1)
    for row in range(1, 22):
        depth = row / 21
        y = HORIZON + (HEIGHT - HORIZON) * depth ** 2.2
        draw.line([(0, y), (WIDTH, y)], fill=GRID, width=1)


def draw_shapes(draw):
    floor = HORIZON + 110
    for x, size, lift in ((230, 120, 0), (350, 120, 0), (290, 120, 120), (700, 70, 0)):
        draw.rectangle([x, floor - lift - size, x + size, floor - lift], fill=SILHOUETTE)
    draw.polygon([(1260, floor), (1680, floor), (1680, floor - 150)], fill=SILHOUETTE)
    draw.rectangle([1680, floor - 150, 1760, floor], fill=SILHOUETTE)


def main():
    picture = Image.new("RGB", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(picture)
    draw_sky_and_floor(draw)
    draw_grid(draw)
    draw_shapes(draw)
    picture = picture.filter(ImageFilter.GaussianBlur(2))
    picture.save(sys.argv[1], optimize=True)


main()
