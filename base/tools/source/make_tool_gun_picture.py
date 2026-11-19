# Builds the tool gun's picture for the spawn menu (`picture` on its spawn list item): a light gray
# body, a dark grip and nozzle, a glowing teal emitter, and a blank glowing side panel. Nothing
# on it is written or printed. It's only a picture: the tool gun is held as the arms pack draws it.
# Its nozzle points along Blender's +Y (forward in the game), its top up (+Z). Run with Blender:
#   blender --background --python make_tool_gun_picture.py
# It writes assets/models/tool_gun_picture.glb and its entry in assets/models.toml.
import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box, tube  # noqa: E402

NAME = "tool_gun_picture"
# name: (base color, roughness, metal, glow strength)
LOOKS = {
    "shell": ((0.78, 0.79, 0.8), 0.4, 0.0, 0.0),
    "dark": ((0.14, 0.14, 0.15), 0.5, 0.5, 0.0),
    "teal_glow": ((0.2, 0.9, 0.8), 0.3, 0.0, 4.0),
    "screen": ((0.05, 0.25, 0.28), 0.1, 0.0, 1.5),
}
PARTS = [
    box((0.06, 0.26, 0.1), (0, 0, 0.03), "shell"),
    box((0.03, 0.18, 0.015), (0, 0, 0.088), "dark"),
    box((0.065, 0.03, 0.08), (0, -0.14, 0.03), "dark"),
    tube(0.022, 0.1, (0, 0.17, 0.04), "dark"),
    tube(0.03, 0.02, (0, 0.2, 0.04), "teal_glow"),
    tube(0.012, 0.03, (0, 0.23, 0.04), "teal_glow"),
    box((0.008, 0.09, 0.05), (0.034, -0.02, 0.045), "screen"),
    box((0.04, 0.06, 0.12), (0, -0.07, -0.06), "dark"),
]


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    model, _ = model_kit.parts_model(NAME, PARTS, looks)
    model_kit.export_glb(model, MOD_FOLDER / "assets" / "models")
    model_kit.keep_manifest_entry(MOD_FOLDER / "assets" / "models.toml", NAME,
                                  model_kit.manifest_entry(NAME, "box", 1.0, "plastic"))
    print(f"Made {NAME} in {MOD_FOLDER / 'assets'}")


main()
