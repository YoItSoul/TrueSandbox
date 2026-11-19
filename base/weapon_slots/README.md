# Weapon Slots

A row along the top of the screen showing what you carry in each slot, with the weapon in your hands lit up. In Sandbox the slots are numbers 1 to 6 and each weapon picks its own (`slotNumber`, then `priority`); in modes that use categories, 1 to 5 are primary, secondary, melee, tool, and utility. Boxes show only the key number and the weapons. It shows for a few seconds whenever you switch, pick up, or drop a weapon, then fades away. With high contrast on in the game's settings, the boxes are solid.

Game modes add it with `includes = ["weapon_slots"]`. Sandbox does. A mode that wants a clear screen can leave it out.

All of it is `client/slots.luau`: one `UI.canvas` that paints the boxes, and only paints again when something changes or while it fades. It's a good place to start for your own HUD pieces.
