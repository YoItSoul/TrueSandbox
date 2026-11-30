--!strict

-- ============================================================
-- Door repairs
-- ============================================================
-- Doors that came with the map (no owner) come back after a while
-- once broken: a lost panel or a smashed frame. Each is rebuilt where
-- it first stood, shut, locked if it was locked, but only once nobody
-- is standing in the doorway, so it never closes on anyone.

local Repairs = {}

export type Plan = {
    model: string,
    position: vector,
    rotation: vector,
    tags: { string },
    locked: boolean,
    unbreakable: boolean,
    brokenAt: number?,
}

local plans: { [number]: Plan } = {}

-- How long a broken door stays broken, in seconds of the game's clock
-- (Timers.now()), so it's as long at any frame rate. Game modes change
-- it with "doors:setup".
Repairs.seconds = 600
-- How close a player can be to the doorway's middle before a rebuild
-- waits for them to move.
local CLEAR_METERS = 1.2

-- Called right after a door is set up, so the map has had its say
-- (locking it, making it unbreakable), with where it stands shut.
function Repairs.remember(frame: ServerEntity, position: vector, rotation: vector)
    if frame.owner or plans[frame.id] then
        return
    end
    plans[frame.id] = {
        model = frame.model,
        position = position,
        rotation = rotation,
        tags = frame.tags,
        locked = frame:getValue("locked") == true,
        unbreakable = frame:getValue("unbreakable") == true,
    }
end

function Repairs.broken(doorId: number)
    local plan = plans[doorId]
    if plan and not plan.brokenAt then
        plan.brokenAt = Timers.now()
    end
end

local function isClear(plan: Plan): boolean
    for _, player in Players.inRadius(plan.position, CLEAR_METERS) do
        if player.isAlive then
            return false
        end
    end
    return true
end

-- The doors due to be rebuilt now, by their old id. `all` takes every
-- broken door at once, for a fresh round.
function Repairs.due(all: boolean?): { [number]: Plan }
    local due = {}
    for id, plan in plans do
        local brokenAt = plan.brokenAt
        if brokenAt and (all or (Timers.now() - brokenAt >= Repairs.seconds and isClear(plan))) then
            due[id] = plan
        end
    end
    return due
end

-- A rebuilt door takes over its plan under its new id.
function Repairs.rebuilt(oldId: number, newId: number)
    local plan = plans[oldId]
    plans[oldId] = nil
    if plan then
        plan.brokenAt = nil
        plans[newId] = plan
    end
end

return Repairs
