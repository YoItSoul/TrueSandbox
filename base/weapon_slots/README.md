# Weapon Slots

A row along the top of the screen showing what you carry in each slot, with the weapon in your hands lit up. It shows for a few seconds whenever you switch, pick up, or drop a weapon, then fades away.

## For modders

- Game modes add it with `includes = ["weapon_slots"]`. Sandbox does. A mode that wants a clear screen can leave it out.
- In Sandbox the slots are numbers 1 to 6 and each weapon picks its own (`slotNumber`, then `priority`).
- In modes that use categories, the keys go through the mode's slots in order ([`Weapons.getSlots()`](https://truedocs.studioblack.dev/api/weapons/get-slots/), which the server's [`Weapons.setSlots`](https://truedocs.studioblack.dev/api/weapons/set-slots/) sends to every player's game): 1 to 5 are primary, secondary, melee, tool, and utility unless the mode lists its own.
- Boxes show only the key number and the weapons.

## Files

- `client/slots.luau`: all of it: one `UI.canvas` that paints the boxes, and only paints again when something changes or while it fades. It's a good place to start for your own HUD pieces.
