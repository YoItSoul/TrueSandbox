import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box, tube  # noqa: E402

NAME = "stun_grenade_picture"
LOOKS = {
    "can": ((0.72, 0.73, 0.75), 0.5, 0.0, 0.0),
    "band": ((0.12, 0.42, 0.85), 0.5, 0.0, 0.0),
    "fuse": ((0.5, 0.51, 0.53), 0.4, 0.6, 0.0),
}
PARTS = [
    tube(0.028, 0.09, (0, 0, 0), "can", along="z"),
    tube(0.0285, 0.016, (0, 0, 0.012), "band", along="z"),
    tube(0.014, 0.024, (0, 0, 0.057), "fuse", along="z"),
    box((0.01, 0.01, 0.08), (0.032, 0, 0.014), "fuse"),
    tube(0.011, 0.004, (-0.02, 0, 0.072), "fuse"),
]


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    model, _ = model_kit.parts_model(NAME, PARTS, looks)
    model_kit.export_glb(model, MOD_FOLDER / "assets" / "models")
    model_kit.keep_manifest_entry(MOD_FOLDER / "assets" / "models.toml", NAME,
                                  model_kit.manifest_entry(NAME, "box", 0.4, "metal"))
    print(f"Made {NAME} in {MOD_FOLDER / 'assets'}")


main()
