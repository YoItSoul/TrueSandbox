import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box, tube  # noqa: E402

NAME = "beanbag_shotgun_picture"
LOOKS = {
    "orange": ((0.95, 0.42, 0.06), 0.55, 0.0, 0.0),
    "metal": ((0.3, 0.3, 0.32), 0.45, 0.6, 0.0),
}
PARTS = [
    box((0.04, 0.3, 0.07), (0, -0.33, -0.01), "orange"),
    box((0.045, 0.22, 0.075), (0, -0.07, 0.01), "metal"),
    box((0.034, 0.05, 0.1), (0, -0.15, -0.065), "orange"),
    tube(0.012, 0.58, (0, 0.33, 0.035), "metal"),
    tube(0.011, 0.46, (0, 0.27, 0.005), "metal"),
    box((0.046, 0.16, 0.046), (0, 0.2, 0.005), "orange"),
]


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    model, _ = model_kit.parts_model(NAME, PARTS, looks)
    model_kit.export_glb(model, MOD_FOLDER / "assets" / "models")
    model_kit.keep_manifest_entry(MOD_FOLDER / "assets" / "models.toml", NAME,
                                  model_kit.manifest_entry(NAME, "box", 3.2, "metal"))
    print(f"Made {NAME} in {MOD_FOLDER / 'assets'}")


main()
