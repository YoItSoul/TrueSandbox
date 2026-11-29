# Builds the odd weapons' own models: still models of blocks and tubes in a few plain colors, for
# the spawn menu's pictures and for a gun lying in the world (a weapon's `model`). First person
# still uses Basic Weapons' rifle and pistol. Nothing on them is written or printed.
# Each model's barrel points along Blender's +Y (forward in the game), with its top up (+Z), and
# its middle at the origin. Run with Blender, from anywhere:
#   blender --background --python make_odd_weapons.py
# It writes assets/models/<name>.glb and assets/models.toml in this mod, and source/odd_weapons.blend.
import pathlib
import sys

MOD_FOLDER = pathlib.Path(__file__).resolve().parent.parent
sys.path.append(str(MOD_FOLDER.parent.parent / "tools" / "blender"))

import model_kit  # noqa: E402
from model_kit import box, tube  # noqa: E402

# name: (base color, roughness, metal, glow strength)
LOOKS = {
    "gun_metal": ((0.13, 0.13, 0.14), 0.45, 0.6, 0.0),
    "worn_metal": ((0.32, 0.33, 0.34), 0.4, 0.6, 0.0),
    "wood": ((0.42, 0.25, 0.13), 0.7, 0.0, 0.0),
    "olive": ((0.29, 0.33, 0.19), 0.65, 0.0, 0.0),
    "safety_yellow": ((0.86, 0.66, 0.08), 0.5, 0.0, 0.0),
    "warning_orange": ((0.9, 0.42, 0.06), 0.5, 0.0, 0.0),
    "lens": ((0.02, 0.02, 0.03), 0.08, 0.0, 0.0),
    "string": ((0.82, 0.78, 0.68), 0.8, 0.0, 0.0),
    "blue_glow": ((0.3, 0.7, 1.0), 0.3, 0.0, 4.0),
    "orange_glow": ((1.0, 0.65, 0.25), 0.3, 0.0, 4.0),
    "red_glow": ((1.0, 0.12, 0.08), 0.3, 0.0, 6.0),
    "red_paint": ((0.62, 0.08, 0.06), 0.55, 0.0, 0.0),
}
PICTURE_COLORS = {
    "gun_metal": (0.3, 0.3, 0.32),
    "worn_metal": (0.5, 0.51, 0.53),
}

SHOTGUN = [
    box((0.04, 0.3, 0.07), (0, -0.33, -0.01), "wood"),
    box((0.045, 0.22, 0.075), (0, -0.07, 0.01), "gun_metal"),
    box((0.034, 0.05, 0.1), (0, -0.15, -0.065), "wood"),
    tube(0.012, 0.58, (0, 0.33, 0.035), "gun_metal"),
    tube(0.011, 0.46, (0, 0.27, 0.005), "gun_metal"),
    box((0.046, 0.16, 0.046), (0, 0.2, 0.005), "wood"),
]

GRENADE_LAUNCHER = [
    tube(0.075, 0.13, (0, 0.02, 0), "gun_metal"),
    tube(0.032, 0.3, (0, 0.23, 0.03), "worn_metal"),
    box((0.035, 0.26, 0.03), (0, 0.06, 0.085), "gun_metal"),
    box((0.042, 0.24, 0.06), (0, -0.21, 0), "olive"),
    box((0.034, 0.05, 0.1), (0, -0.07, -0.08), "olive"),
    box((0.03, 0.045, 0.085), (0, 0.19, -0.05), "olive"),
]

ROCKET_LAUNCHER = [
    tube(0.055, 1.0, (0, 0, 0), "olive"),
    tube(0.07, 0.08, (0, 0.52, 0), "olive"),
    tube(0.066, 0.06, (0, -0.51, 0), "gun_metal"),
    box((0.03, 0.05, 0.1), (0, 0.0, -0.1), "gun_metal"),
    box((0.03, 0.05, 0.09), (0, 0.2, -0.095), "gun_metal"),
    box((0.022, 0.09, 0.05), (-0.065, 0.12, 0.05), "gun_metal"),
]

BOMB_MARKER = [
    box((0.065, 0.16, 0.065), (0, 0.03, 0.045), "safety_yellow"),
    tube(0.024, 0.03, (0, 0.125, 0.045), "lens"),
    tube(0.008, 0.008, (0, 0.142, 0.045), "red_glow"),
    box((0.032, 0.05, 0.1), (0, -0.02, -0.04), "gun_metal"),
    tube(0.003, 0.12, (0.022, -0.035, 0.14), "gun_metal", along="z"),
]

GRAVITY_GUN = [
    box((0.085, 0.26, 0.085), (0, 0, 0.02), "warning_orange"),
    tube(0.03, 0.04, (0, 0.15, 0.02), "orange_glow"),
    box((0.012, 0.15, 0.012), (0, 0.2, 0.075), "worn_metal"),
    box((0.012, 0.15, 0.012), (-0.048, 0.2, -0.02), "worn_metal"),
    box((0.012, 0.15, 0.012), (0.048, 0.2, -0.02), "worn_metal"),
    box((0.035, 0.05, 0.11), (0, -0.06, -0.07), "gun_metal"),
    box((0.045, 0.1, 0.05), (0, -0.17, 0.02), "gun_metal"),
]

LIGHTNING_GUN = [
    box((0.06, 0.3, 0.08), (0, -0.05, 0), "gun_metal"),
    tube(0.012, 0.3, (0, 0.24, 0), "worn_metal"),
    tube(0.04, 0.015, (0, 0.13, 0), "blue_glow"),
    tube(0.04, 0.015, (0, 0.17, 0), "blue_glow"),
    tube(0.04, 0.015, (0, 0.21, 0), "blue_glow"),
    tube(0.04, 0.015, (0, 0.25, 0), "blue_glow"),
    tube(0.018, 0.03, (0, 0.4, 0), "blue_glow"),
    box((0.034, 0.05, 0.1), (0, -0.09, -0.08), "gun_metal"),
    box((0.04, 0.18, 0.06), (0, -0.29, -0.01), "gun_metal"),
]

CROSSBOW = [
    box((0.045, 0.7, 0.06), (0, 0, 0), "wood"),
    box((0.62, 0.03, 0.025), (0, 0.3, 0.012), "gun_metal"),
    box((0.56, 0.006, 0.006), (0, 0.11, 0.025), "string"),
    tube(0.004, 0.42, (0, 0.24, 0.04), "worn_metal"),
    box((0.034, 0.05, 0.1), (0, -0.13, -0.07), "wood"),
    box((0.08, 0.02, 0.05), (0, 0.36, -0.01), "gun_metal"),
]

RAILGUN = [
    box((0.07, 0.4, 0.09), (0, -0.1, 0), "gun_metal"),
    box((0.016, 0.5, 0.03), (-0.022, 0.35, 0.01), "worn_metal"),
    box((0.016, 0.5, 0.03), (0.022, 0.35, 0.01), "worn_metal"),
    box((0.008, 0.46, 0.012), (0, 0.35, 0.01), "blue_glow"),
    tube(0.015, 0.12, (-0.046, -0.05, 0.02), "blue_glow"),
    tube(0.015, 0.12, (0.046, -0.05, 0.02), "blue_glow"),
    tube(0.018, 0.14, (0, -0.02, 0.075), "gun_metal"),
    box((0.034, 0.05, 0.1), (0, -0.12, -0.08), "gun_metal"),
    box((0.05, 0.22, 0.07), (0, -0.4, -0.01), "gun_metal"),
]

# name: (parts, mass in kg)
WEAPONS = {
    "odd_shotgun": (SHOTGUN, 3.2),
    "odd_grenade_launcher": (GRENADE_LAUNCHER, 4.5),
    "odd_rocket_launcher": (ROCKET_LAUNCHER, 6.0),
    "odd_bomb_marker": (BOMB_MARKER, 1.2),
    "odd_gravity_gun": (GRAVITY_GUN, 3.0),
    "odd_lightning_gun": (LIGHTNING_GUN, 4.0),
    "odd_crossbow": (CROSSBOW, 3.5),
    "odd_railgun": (RAILGUN, 6.5),
}


CROWBAR_PICTURE = [
    box((0.022, 0.62, 0.022), (0, 0.08, 0), "red_paint"),
    box((0.022, 0.03, 0.09), (0, 0.4, 0.034), "worn_metal"),
    box((0.03, 0.06, 0.008), (0, -0.25, -0.006), "worn_metal"),
]

HAND_GRENADE_PICTURE = [
    tube(0.032, 0.08, (0, 0, 0), "olive", along="z"),
    tube(0.016, 0.022, (0, 0, 0.05), "worn_metal", along="z"),
    box((0.012, 0.01, 0.075), (0.033, 0, 0.012), "worn_metal"),
    tube(0.012, 0.004, (-0.022, 0, 0.066), "worn_metal"),
]

PICTURES = {f"{name}_picture": parts for name, (parts, _) in WEAPONS.items()} | {
    "odd_crowbar_picture": CROWBAR_PICTURE,
    "odd_hand_grenade_picture": HAND_GRENADE_PICTURE,
}


def picture_looks():
    return {
        name: model_kit.make_look(f"picture_{name}", PICTURE_COLORS.get(name, color), roughness, metal, glow)
        for name, (color, roughness, metal, glow) in LOOKS.items()
    }


def main():
    model_kit.clear_scene()
    looks = {name: model_kit.make_look(name, *look) for name, look in LOOKS.items()}
    made = []
    entries = []
    for name, (parts, mass) in WEAPONS.items():
        made.append(model_kit.parts_model(name, parts, looks))
        entries.append(model_kit.manifest_entry(name, "box", mass, "metal"))
    lighter = picture_looks()
    for name, parts in PICTURES.items():
        made.append(model_kit.parts_model(name, parts, lighter))
        entries.append(model_kit.manifest_entry(name, "box", 0.5, "metal"))
    model_kit.save_mod_assets(made, entries, MOD_FOLDER, "odd_weapons.blend")
    print(f"Made {len(made)} odd weapon models and pictures in {MOD_FOLDER / 'assets'}")


main()
