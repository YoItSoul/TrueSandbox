# Builds the carry tool's picture for the spawn menu (`picture` on its spawn list item): a fist in
# a plain tan work glove gripping the handle of a wooden crate. Nothing on it is written or
# printed. It's only a picture: what the carry tool holds is the thing itself.
# Run with Blender:
#   blender --background --python make_carry_picture.py
# It writes assets/models/carry_picture.glb and its entry in assets/models.toml.
import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box, tube  # noqa: E402

NAME = "carry_picture"
# name: (base color, roughness, metal, glow strength)
LOOKS = {
    "glove": ((0.62, 0.5, 0.36), 0.8, 0.0, 0.0),
    "cuff": ((0.42, 0.33, 0.23), 0.85, 0.0, 0.0),
    "wood": ((0.5, 0.33, 0.18), 0.75, 0.0, 0.0),
    "metal": ((0.3, 0.31, 0.32), 0.45, 0.6, 0.0),
}
PARTS = [
    box((0.22, 0.3, 0.16), (0, 0, -0.13), "wood"),
    box((0.012, 0.012, 0.06), (0, -0.07, -0.03), "metal"),
    box((0.012, 0.012, 0.06), (0, 0.07, -0.03), "metal"),
    tube(0.011, 0.16, (0, 0, 0.0), "metal"),
    box((0.07, 0.09, 0.06), (0, 0, 0.012), "glove"),
    box((0.074, 0.08, 0.018), (0.0, 0, -0.022), "glove"),
    box((0.02, 0.05, 0.022), (-0.042, 0.02, 0.02), "glove"),
    box((0.06, 0.06, 0.05), (0, -0.03, 0.065), "cuff"),
]


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    model, _ = model_kit.parts_model(NAME, PARTS, looks)
    model_kit.export_glb(model, MOD_FOLDER / "assets" / "models")
    model_kit.keep_manifest_entry(MOD_FOLDER / "assets" / "models.toml", NAME,
                                  model_kit.manifest_entry(NAME, "box", 1.0, "wood"))
    print(f"Made {NAME} in {MOD_FOLDER / 'assets'}")


main()
