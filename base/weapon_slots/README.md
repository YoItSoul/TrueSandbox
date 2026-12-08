# Weapon Slots

One thin row along the top of the screen, a cell per slot with the number of the key that picks it. The slot in your hands names the weapon you're holding, with a line under it, in the accent. A slot with something in it has a white number, an empty one a grey number. It shows for a few seconds whenever you switch, pick up, or drop a weapon, then fades away.

Press **I** (D-pad Up on a controller) to inspect the gun in your hands: it plays its inspect animation, if it has one, when it's ready and not aimed. A shot, a reload, or aiming stops it. The key is "Inspect weapon" on the Keys page.

## For modders

- Game modes add it with `includes = ["weapon_slots"]`. Base does, so every mode has it unless it says `excludes = ["weapon_slots"]`.
- In Sandbox the slots are numbers 1 to 6 and each weapon picks its own (`slotNumber`, then `priority`).
- In modes that use categories, the keys go through the mode's slots in order ([`Weapons.getSlots()`](https://truedocs.studioblack.dev/api/weapons/get-slots/), which the server's [`Weapons.setSlots`](https://truedocs.studioblack.dev/api/weapons/set-slots/) sends to every player's game): 1 to 5 are primary, secondary, melee, tool, and utility unless the mode lists its own.
- Inspecting calls [`Weapons.inspect()`](https://truedocs.studioblack.dev/api/weapons/inspect/) when the `weapon_inspect` action is pressed.
- Only the weapon in your hands is named. The other weapons in its slot, and in the other slots, show as numbers only.

## Files

- `client/slots.luau`: the row: one `UI.canvas` that paints the row, and only paints again when something changes or while it fades. It's a good place to start for your own HUD pieces.
- `client/inspect.luau`: the Inspect weapon key.
