--!strict

-- ============================================================
-- The hand: what it's doing, as your own game sees it
-- ============================================================
-- The server decides what the hand does (server/hand.luau) and
-- writes its mode into a player value only you can see. Both
-- client files read it from here: client/arms.luau to pose your
-- arms, and client/hints.luau to say what your keys do.
--
-- A file in a modules folder never runs on its own; it only runs
-- when another file asks for it with require.
-- ============================================================

local Hand = require("../../shared/hand")

-- Until you spawn there's no local player to read (the game is still
-- loading, say), so the hand is away.
local function isHoldingHand(): boolean
    if not LocalPlayer:isValid() then
        return false
    end
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon:isValid() and weapon.name == Hand.name
end

-- "away" while the hand isn't out (you're holding a gun, say),
-- otherwise the server's mode: "empty", "reaching", "pickedUp",
-- or "pulled".
local function currentMode(): string
    if not isHoldingHand() then
        return "away"
    end
    return LocalPlayer:getValue("handMode", "empty")
end

return table.freeze({
    isHoldingHand = isHoldingHand,
    currentMode = currentMode,
})
