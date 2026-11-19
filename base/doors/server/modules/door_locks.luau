--!strict

-- ============================================================
-- Broken locks
-- ============================================================
-- Shoot or blow the lock out of a door (the latch by its handle) and
-- nothing holds it shut: it swings open, the way the hit pushed it.
-- Breakables says which way that was; a lock that fell out because
-- everything around it broke opens away from the nearest player.

local DoorLocks = {}

type Waiting = { at: vector, open: (from: vector) -> () }

local waiting: { [number]: Waiting } = {}
-- How long to wait for breakables to say how the lock was hit.
local WAIT_SECONDS = 0.05
local NEAREST_METERS = 15

local function nearestPlayerTo(at: vector): vector?
    local nearest: vector? = nil
    local nearestDistance = math.huge
    for _, player in Players.inRadius(at, NEAREST_METERS) do
        local distance = vector.magnitude(player.position - at)
        if player.isAlive and distance < nearestDistance then
            nearest, nearestDistance = player.position, distance
        end
    end
    return nearest
end

-- The lock fragment `fragmentId` is gone from where it was (`at`);
-- `open` swings its door open away from a spot.
function DoorLocks.lost(fragmentId: number, at: vector, open: (from: vector) -> ())
    waiting[fragmentId] = { at = at, open = open }
    Timers.after(WAIT_SECONDS, function()
        local lock = waiting[fragmentId]
        if lock then
            waiting[fragmentId] = nil
            lock.open(nearestPlayerTo(lock.at) or lock.at)
        end
    end)
end

Messages.listen("breakables:broken", function(data: any)
    local lock = if type(data) == "table" then waiting[data.entity] else nil
    if not lock then
        return
    end
    waiting[data.entity] = nil
    local direction = data.direction
    local push = if type(direction) == "table"
        then vector.create(direction[1], direction[2], direction[3])
        else vector.zero
    -- The door goes the way the hit went, so it opens away from where
    -- the hit came from.
    lock.open(lock.at - push)
end)

return table.freeze(DoorLocks)
