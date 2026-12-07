"""Builds the Text tool's sign, assets/models/sign.glb: a plain dark board for words, 1 m wide and
0.6 m tall, 4 cm thick, with a thin darker frame round its face. Nothing on it is written or
printed; the words are drawn by the game (UI.worldLabel).

Its face looks toward +Z, its middle is at the origin, and its face is 2 cm in front of it.

    python make_sign.py

Plain Python, no Blender and no pictures, with the caliper's helpers (make_tool_gun.py).
"""

from make_tool_gun import OUT, Mesh, box, write_glb

# name: (color, roughness, metal, glow)
LOOKS = {
    "board": ("#1C1F27", 0.7, 0.0, 0.0),
    "frame": ("#14161C", 0.8, 0.0, 0.0),
}

WIDTH, HEIGHT, DEPTH = 1.0, 0.6, 0.04
FRAME = 0.025  # how wide the frame is round the face
LIP = 0.004  # how far the frame stands out of the face


def parts() -> dict[str, Mesh]:
    meshes = {name: Mesh() for name in LOOKS}
    box(meshes["board"], (0.0, 0.0, 0.0), (WIDTH, HEIGHT, DEPTH))
    front = DEPTH / 2 + LIP / 2
    for y in (HEIGHT / 2 - FRAME / 2, -HEIGHT / 2 + FRAME / 2):
        box(meshes["frame"], (0.0, y, front), (WIDTH, FRAME, LIP))
    for x in (WIDTH / 2 - FRAME / 2, -WIDTH / 2 + FRAME / 2):
        box(meshes["frame"], (x, 0.0, front), (FRAME, HEIGHT - 2 * FRAME, LIP))
    return meshes


if __name__ == "__main__":
    write_glb(OUT / "sign.glb", "sign", parts(), LOOKS, "sign")
