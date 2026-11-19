# Basic Weapons

A simple pistol and rifle with blocky placeholder models. They're here to test weapons, and as an example to copy when making your own.

| Weapon | Slot | Fire mode | Magazine | Damage |
| --- | --- | --- | --- | --- |
| `pistol_basic` | secondary | semi | 15 | 22 |
| `rifle_basic` | primary | auto | 30 | 30 |

There's also `red_dot_basic`, an optic for the rifle that zooms 1.6 times when aiming.

Other mods can hand them out with `Weapons.get("rifle_basic")` and `Weapons.getAttachment("red_dot_basic")`.

The models are made by `tools/blender/make_basic_weapons.py`.
