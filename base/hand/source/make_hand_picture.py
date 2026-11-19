# Builds the hand's picture for the spawn menu (`picture` on its spawn list item): an open hand in
# a plain tan work glove, fingers up, thumb out to the side, with a darker cuff. Nothing on it is
# written or printed. It's only a picture: the hand is drawn by the arms pack, when there is one.
# Run with Blender:
#   blender --background --python make_hand_picture.py
# It writes assets/models/hand_picture.glb and its entry in assets/models.toml.
import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box  # noqa: E402

NAME = "hand_picture"
# name: (base color, roughness, metal, glow strength)
LOOKS = {
    "glove": ((0.62, 0.5, 0.36), 0.8, 0.0, 0.0),
    "cuff": ((0.42, 0.33, 0.23), 0.85, 0.0, 0.0),
}
PARTS = [
    box((0.085, 0.028, 0.09), (0, 0, 0), "glove"),
    box((0.019, 0.024, 0.075), (-0.031, 0, 0.083), "glove"),
    box((0.019, 0.024, 0.082), (-0.01, 0, 0.086), "glove"),
    box((0.019, 0.024, 0.078), (0.011, 0, 0.084), "glove"),
    box((0.017, 0.022, 0.062), (0.031, 0, 0.076), "glove"),
    box((0.05, 0.024, 0.022), (-0.066, 0, 0.012), "glove"),
    box((0.095, 0.035, 0.035), (0, 0, -0.06), "cuff"),
]


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    model, _ = model_kit.parts_model(NAME, PARTS, looks)
    model_kit.export_glb(model, MOD_FOLDER / "assets" / "models")
    model_kit.keep_manifest_entry(MOD_FOLDER / "assets" / "models.toml", NAME,
                                  model_kit.manifest_entry(NAME, "box", 0.3, "fabric"))
    print(f"Made {NAME} in {MOD_FOLDER / 'assets'}")


main()
