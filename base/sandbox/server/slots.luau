--!strict

-- In Sandbox, every weapon picks its own number key with slotNumber
-- (the hand is 1). Weapons sharing a number go in priority order,
-- then by name. Both sides set it, so the HUD numbers match the keys.
Weapons.setSlotStyle("numbers")
