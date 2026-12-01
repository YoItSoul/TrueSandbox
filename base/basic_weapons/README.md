# Basic Weapons

A simple pistol and rifle with blocky placeholder models, plus a red dot sight for the rifle. They're here to test weapons, and as an example to copy when making your own.

## For modders

- Hand them out with `Weapons.get("rifle_basic")` and `Weapons.getAttachment("red_dot_basic")` ([Weapons.get](https://truedocs.studioblack.dev/api/weapons/get/), [Weapons.getAttachment](https://truedocs.studioblack.dev/api/weapons/get-attachment/)). To make your own, see [Make a weapon](https://truedocs.studioblack.dev/start/weapon/).
- `pistol_basic`: secondary slot, semi, magazine 15, damage 22.
- `rifle_basic`: primary slot, auto, magazine 30, damage 30.
- `red_dot_basic`: an optic for the rifle that zooms 1.6 times when aiming.
- The models are made by `tools/blender/make_basic_weapons.py`.
- It holds its guns with arms of its own: `arms`, the open mannequin's arms (CC-BY 4.0, see CREDITS.md), and the `rifle`, `pistol`, `handgun`, and `hand` holds, with clips made by `source/make_arms.gd`. A mod that defines a hold by the same name later wins, so a weapons pack can bring its own.
