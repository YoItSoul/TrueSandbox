--!strict

-- ============================================================
-- Traitor: where bodies lie, and whether a press searches one
-- ============================================================
-- server/bodies.luau searches the body a player looks at when they
-- press use on nothing else; server/evidence.luau asks the same
-- question so that press is a search, never the start of a wipe.
-- ============================================================

local BodySearch = require("../../shared/body_search")
local Roles = require("./roles")

-- A person's position is the middle of their body; a body lies this far below it.
local BODY_BELOW_MIDDLE = 0.75

local BodySpots = {}

-- Where a dead player's body lies now: bodies can be dragged (the
-- carry tool).
function BodySpots.of(dead: ServerPlayer): vector
    local handle = dead.bodyAnchor
    return if handle then handle.position else dead.position - vector.create(0, BODY_BELOW_MIDDLE, 0)
end

-- Whether pressing use now would search a body: one of the round's
-- dead lies within reach, in front of them, in plain view.
function BodySpots.isInSight(person: ServerPlayer): boolean
    for _, dead in Players.all() do
        local isRoundBody = not dead.isAlive and Roles.of(dead.matchId) ~= nil
        if isRoundBody and BodySearch.distance(person, BodySpots.of(dead), dead) ~= nil then
            return true
        end
    end
    return false
end

return BodySpots
