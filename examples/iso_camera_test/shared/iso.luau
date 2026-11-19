--!strict

-- ============================================================
-- What both sides agree on
-- ============================================================
-- The tag on the roof pieces (the camera hides the roof you stand
-- under, server/house.luau puts it on), the farthest a click may send
-- you, and the three messages between the two sides.
-- ============================================================

local ROOF_TAG = "iso_roof"
local FARTHEST_CLICK_METERS = 40

-- The player's game asks to walk to a point; the server decides.
local WalkTo: EventDescriptor<{ position: vector }> = Net.define("walk_to", { position = "vector" })
-- The server tells each player's game which entity is Pip's body,
-- and Pip's health, so it can put a name and a health bar over them.
local PipIs: EventDescriptor<{ pip: Entity, health: number, maxHealth: number }> =
    Net.define("pip_is", { pip = "entity", health = "number", maxHealth = "number" })
-- What Pip says when you talk to them.
local Said: EventDescriptor<{ line: string }> = Net.define("said", { line = "string" })

return table.freeze({
    ROOF_TAG = ROOF_TAG,
    FARTHEST_CLICK_METERS = FARTHEST_CLICK_METERS,
    WalkTo = WalkTo,
    PipIs = PipIs,
    Said = Said,
})
