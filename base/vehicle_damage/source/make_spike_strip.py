"""Builds the spike strip, assets/models/spike_strip.glb: a row of dark hinged plates, 3 m long,
each with two rows of short steel spikes, and a pin between each pair. Nothing on it is written or
printed.

It lies along X, across a road, with its bottom on the origin's ground.

    python make_spike_strip.py

Plain Python, no Blender and no pictures, with the tool gun's helpers
(base/tools/source/make_tool_gun.py).
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "source"))

from make_tool_gun import Mesh, box, cylinder, write_glb  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "assets" / "models"

# name: (color, roughness, metal, glow)
LOOKS = {
    "plate": ("#2B2E33", 0.9, 0.0, 0.0),
    "spike": ("#B9BFC7", 0.35, 0.9, 0.0),
    "pin": ("#6E737A", 0.5, 0.8, 0.0),
}

PLATES = 10
PLATE_LENGTH = 0.28
GAP = 0.02
WIDTH = 0.22
THICKNESS = 0.025
SPIKE_HEIGHT = 0.05
SPIKE_BASE = 0.018
SPIKES_ALONG = 3
SPIKE_ROWS = (-0.05, 0.05)


def spike(mesh: Mesh, x: float, z: float):
    """A four-sided point standing on the plate."""
    half = SPIKE_BASE / 2
    y = THICKNESS
    tip = (x, y + SPIKE_HEIGHT, z)
    corners = [(x - half, y, z - half), (x + half, y, z - half), (x + half, y, z + half), (x - half, y, z + half)]
    for at in range(4):
        mesh.face([corners[(at + 1) % 4], corners[at], tip])


def parts() -> dict[str, Mesh]:
    meshes = {name: Mesh() for name in LOOKS}
    step = PLATE_LENGTH + GAP
    first = -(PLATES - 1) * step / 2
    for plate in range(PLATES):
        x = first + plate * step
        box(meshes["plate"], (x, THICKNESS / 2, 0.0), (PLATE_LENGTH, THICKNESS, WIDTH))
        for along in range(SPIKES_ALONG):
            sx = x + (along - (SPIKES_ALONG - 1) / 2) * PLATE_LENGTH / SPIKES_ALONG
            for row, z in enumerate(SPIKE_ROWS):
                spike(meshes["spike"], sx + (row - 0.5) * 0.03, z)
        if plate < PLATES - 1:
            for z in (-WIDTH / 3, WIDTH / 3):
                cylinder(meshes["pin"], (x + step / 2, THICKNESS / 2, z), 0.008, 0.05, sides=8)
    return meshes


if __name__ == "__main__":
    write_glb(OUT / "spike_strip.glb", "spike_strip", parts(), LOOKS, "spike_strip")
