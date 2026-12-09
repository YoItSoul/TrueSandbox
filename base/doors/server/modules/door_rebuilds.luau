--!strict

-- ============================================================
-- Rebuilding doors
-- ============================================================
-- Broken map doors come back once door_repairs.luau says it's time,
-- and "doors:reset" rebuilds them all and shuts the open ones for a
-- new round.
-- Whether doors break, and how long they stay broken, come through
-- "doors:setup" in doors.luau.

local DoorList = require("./door_list")
local Fragments = require("./door_fragments")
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

-- "doors:reset" rebuilds the broken doors at once and shuts the open
-- ones, for a fresh start. Moving a door moves its ninety fragments
-- too, so a door already shut stays put, and the open ones shut a few
-- each physics step: shutting every door in one step held up a
-- round's start (decision 0073).
local SHUT_A_STEP = 4

local toShut: { DoorList.Door } = {}
-- Listening to FixedUpdate only while doors wait to shut.
local shutListener: Connection? = nil

local function shutStep()
    for _ = 1, math.min(SHUT_A_STEP, #toShut) do
        local door = table.remove(toShut, 1) :: DoorList.Door
        if door.entity:isValid() and door.angle == 0 and door.target == 0 then
            door.entity.useText = "Open"
            Fragments.setUseText(door.fragments, "Open")
            DoorList.place(door)
            -- Shut, it's a way through again for routes.
            Fragments.setOpen(door.entity, door.fragments, false)
        end
    end
    if #toShut == 0 and shutListener then
        shutListener:disconnect()
        shutListener = nil
    end
end

Messages.listen("doors:reset", function()
    for oldId, plan in Repairs.due(true) do
        rebuild(oldId, plan)
    end
    -- A door another mod destroyed in this same moment is still listed
    -- until the game says it's gone, so it's left alone.
    for _, door in doors do
        local isOpen = door.angle ~= 0 or door.target ~= 0
        if door.entity:isValid() and isOpen and not table.find(toShut, door) then
            door.angle, door.target = 0, 0
            table.insert(toShut, door)
        end
    end
    if #toShut > 0 and not shutListener then
        shutListener = Events.FixedUpdate:connect(shutStep)
    end
end)

return table.freeze({})
