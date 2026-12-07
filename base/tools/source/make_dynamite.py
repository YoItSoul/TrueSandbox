"""Builds Dynamite's model, assets/models/dynamite.glb: three red sticks side by side, bound
with two bands of dark tape, and a short fuse out of the middle stick's back end. Nothing on it
is written or printed.

The sticks lie along Z, so the bundle rests on its side; its middle is at the origin, and the
fuse comes out at +Z.

    python make_dynamite.py

Plain Python, no Blender and no pictures, with the caliper's helpers (make_tool_gun.py).
"""

from make_tool_gun import OUT, Mesh, box, cylinder, write_glb

# name: (color, roughness, metal, glow)
LOOKS = {
    "paper": ("#B3352B", 0.75, 0.0, 0.0),
    "tape": ("#22252B", 0.6, 0.0, 0.0),
    "fuse": ("#D8C9A6", 0.9, 0.0, 0.0),
}

RADIUS = 0.016
LENGTH = 0.2
# Where each stick's middle sits, seen from its end: two below, one on top between them.
STICKS = [(-RADIUS, -RADIUS * 0.58), (RADIUS, -RADIUS * 0.58), (0.0, RADIUS * 1.15)]
BANDS = (-0.06, 0.06)


def parts() -> dict[str, Mesh]:
    meshes = {name: Mesh() for name in LOOKS}
    for x, y in STICKS:
        cylinder(meshes["paper"], (x, y, 0.0), RADIUS, LENGTH, sides=10)
        for z in BANDS:
            cylinder(meshes["tape"], (x, y, z), RADIUS * 1.08, 0.018, sides=10)
    top_x, top_y = STICKS[2]
    cylinder(meshes["fuse"], (top_x, top_y, LENGTH / 2 + 0.025), 0.0025, 0.05, sides=6)
    box(meshes["fuse"], (top_x, top_y, LENGTH / 2 + 0.052), (0.006, 0.006, 0.006))
    return meshes


if __name__ == "__main__":
    write_glb(OUT / "dynamite.glb", "dynamite", parts(), LOOKS, "dynamite")
