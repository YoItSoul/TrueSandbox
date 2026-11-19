--!strict

-- ============================================================
-- Rebuilding doors
-- ============================================================
-- Broken map doors come back once door_repairs.luau says it's time,
-- and "doors:reset" shuts and rebuilds them all for a new round.
-- Whether doors break, and how long they stay broken, come through
-- "doors:setup" in doors.luau.

local DoorList = require("./door_list")
local Repairs = require("./door_repairs")

local doors = DoorList.doors

-- Rebuilding a broken map door: the old one goes at once, so nothing
-- below still turns it, a fresh one stands where it first stood, and
-- "doors:restored" { door, previous } says so.
local function rebuild(oldId: number, plan: Repairs.Plan)
    local old = doors[oldId]
    if old then
        DoorList.destroy(old)
    end
    local fresh = Entities.spawn(plan.model, plan.position, {
        rotation = plan.rotation,
        frozen = true,
        tags = plan.tags,
        values = { locked = plan.locked, unbreakable = plan.unbreakable },
    })
    Repairs.rebuilt(oldId, fresh.id)
    Messages.post("doors:restored", { door = fresh.id, previous = oldId })
end

-- Checked once a second. Timers on the server keep game time, like
-- the physics step, so the frame rate never changes when a door is back.
Timers.every(1, function()
    for oldId, plan in Repairs.due() do
        rebuild(oldId, plan)
    end
end)

-- "doors:reset" shuts every door and rebuilds the broken ones at once,
-- for a fresh start.
Messages.listen("doors:reset", function()
    for oldId, plan in Repairs.due(true) do
        rebuild(oldId, plan)
    end
    -- A door another mod destroyed in this same moment is still listed
    -- until the game says it's gone, so it's left alone.
    for _, door in doors do
        if door.entity:isValid() then
            door.angle, door.target = 0, 0
            DoorList.place(door)
        end
    end
end)

return table.freeze({})
