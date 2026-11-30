--!strict

-- ============================================================
-- Carry: the tool itself
-- ============================================================
-- This file only describes the tool. What it does when you click
-- lives in server/carry.luau.
--
-- `kind = "tool"` means it never shoots on its own. It sits in the
-- melee slot, after a mode's knife or crowbar.
-- ============================================================

local Carry = Weapons.define({
    name = "carry",
    title = "Carry",
    slot = "melee",
    slotNumber = 1,
    priority = 2,
    kind = "tool",
    hold = "hand", -- Arms packs can define a "hand" hold; without one, nothing is drawn.
    magazineSize = 0,
    aimZoom = 1, -- Right click shouldn't zoom the view.
    drawSeconds = 0.2,
    holsterSeconds = 0.2,
    effects = { impact = "" },
})

Spawnlist.add({ id = "carry", category = "Tools", name = "Carry", gives = Carry, previewModel = "carry_picture" })

return Carry
