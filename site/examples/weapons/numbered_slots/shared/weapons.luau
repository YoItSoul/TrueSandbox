--!strict

-- Every weapon picks its own number key. Both sides set it, so the HUD's numbers match the keys.
Weapons.setSlotStyle("numbers")

local Welder = Weapons.define({
    name = "welder",
    title = "Welder",
    slot = "tool",
    slotNumber = 6,
    priority = 2, -- Lower comes first, so this sits before the tool gun (10).
    magazineSize = 0,
})

return table.freeze({ Welder = Welder })
