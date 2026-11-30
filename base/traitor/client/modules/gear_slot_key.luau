--!strict

-- ============================================================
-- Traitor gear: the key that takes it out
-- ============================================================
-- Bought gear goes with your weapons, put away, so the shop says
-- which key takes it out: "Got the decoy · it's on 5". The key is
-- the one the player chose for that weapon slot in the settings,
-- and the slot follows the mode's way of sorting weapons, like the
-- row of slots at the top of the screen (the weapon_slots mod).
-- On a controller, which has no slot buttons, there's no key to say.
-- ============================================================

-- The game's slot keys, in order. They start on 1 to 6.
local SLOT_ACTIONS = table.freeze({
    "slot_primary",
    "slot_secondary",
    "slot_melee",
    "slot_tool",
    "slot_utility",
    "slot_6",
})

local function slotIndex(weapon: WeaponDescriptor): number?
    if Weapons.getSlotStyle() == "numbers" then
        return weapon.slotNumber
    end
    return table.find(SLOT_ACTIONS, `slot_{weapon.slot}`)
end

-- The key for the weapon named `weaponName`, or nil when no slot
-- key takes it out.
local function keyFor(weaponName: string): string?
    local weapon = Weapons.get(weaponName)
    local index = if weapon then slotIndex(weapon) else nil
    local action = if index then SLOT_ACTIONS[index] else nil
    return if action then Input.action(action).keyText else nil
end

return table.freeze({ keyFor = keyFor })
