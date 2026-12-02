--!strict

-- ============================================================
-- The hand: the weapon itself
-- ============================================================
-- This file only describes the weapon. What it does when you
-- click lives in server/hand.luau.
--
-- `kind = "tool"` tells the game this weapon never shoots on its
-- own. Clicking with it does nothing until a mod listens with
-- Weapons.onAction, which is exactly what server/hand.luau does.
--
-- It sits in the melee slot, so the primary and secondary slots
-- stay free for guns.
-- ============================================================

local Hand = Weapons.define({
    name = "hand",
    slot = "melee",
    slotNumber = 1, -- In Sandbox, key 1...
    priority = 1, -- ...and first in that slot.
    kind = "tool",
    hold = "hand", -- Basic Weapons defines a "hand" hold in its own arms, and an arms pack can replace it.
    magazineSize = 0, -- 0 means it never needs ammo.
    aimZoom = 1, -- Right click shouldn't zoom the view.
    drawSeconds = 0.2,
    holsterSeconds = 0.2,
    effects = { impact = "" },
})

-- Put it in the spawn menu, so anyone can get it back. The hand has no
-- model of its own (the arms pack draws it), so its tile shows a picture
-- made for it: source/make_hand_picture.py builds it in Blender.
Spawnlist.add({ id = "hand", category = "Tools", name = "Hand", gives = Hand, previewModel = "hand_picture" })

return Hand
