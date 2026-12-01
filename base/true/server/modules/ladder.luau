--!strict

-- ============================================================
-- The ladder: a prop you can climb
-- ============================================================
-- "true:ladder" is a kind of entity (Entities.define) on the ladder
-- model, and it carries a ladder zone (Zones.add with ladder = true).
-- Inside the zone, a person walking forward or back climbs, and jump
-- lets go. The zone moves and turns with the ladder, so one leant on
-- a wall or knocked flat is climbed along its rungs, and it goes away
-- with the ladder.
--
-- The model is 0.66 m wide, 2.13 m tall and 0.18 m deep, around its
-- middle. The zone is a little wider, reaches 0.7 m out on both
-- sides so it's climbed from either, and ends half a meter above the
-- top rung, so a climber steps off onto the ledge.
-- ============================================================

local ZONE_SIZE = vector.create(0.8, 2.64, 1.4)
local ZONE_MIDDLE = vector.create(0, 0.25, 0)

-- A ladder back from a save, or every ladder when this mod reloads,
-- comes through here again: it gets one zone, not two.
local function carryZone(ladder: ServerEntity)
    for _, zone in Zones.all() do
        if zone.ladder and zone.entity == ladder then
            zone:destroy()
        end
    end
    Zones.add({ ladder = true, entity = ladder, position = ZONE_MIDDLE, size = ZONE_SIZE })
end

Entities.define("ladder", {
    model = "ladder",
    onSpawned = carryZone,
})

return true
