--!strict

local Drone = require("./drone")

-- ============================================================
-- Hunting
-- ============================================================
-- Drones are hostile military: they go after every player and every
-- character that isn't military too. A drone picks the nearest one it
-- can see, keeps after whoever shot it for a while, and remembers where
-- it last saw its target so it can go and look.

local Hunting = {}

local SIGHT_RANGE = 70
local CHEST = vector.create(0, 1.2, 0)
local GRUDGE_SECONDS = 8

-- A player is an object in the world; a character carries one. A
-- player has no `entity` field (asking for one is an error), so the
-- kind is told by its type.
function Hunting.entityOf(person: Person): Entity
    if typeof(person) == "Character" then
        return (person :: Character).entity
    end
    return person :: ServerPlayer
end

local function isAlive(target: Person): boolean
    return Hunting.entityOf(target):isValid() and target.isAlive
end

local function isEnemy(target: Person): boolean
    return isAlive(target) and not Hunting.entityOf(target):hasTag("military")
end

function Hunting.aimPoint(target: Person): vector
    return Hunting.entityOf(target).position + CHEST
end

-- True when nothing stands between the drone's gun and the target.
function Hunting.canSee(drone: Drone.Drone, target: Person): boolean
    local from = Drone.muzzle(drone)
    local toward = Hunting.aimPoint(target) - from
    local distance = vector.magnitude(toward)
    if distance > SIGHT_RANGE then
        return false
    end
    local hit = Physics.raycast(from, toward / distance, { range = distance, ignore = Drone.parts(drone) })
    return hit == nil or (hit.entity ~= nil and hit.entity.id == Hunting.entityOf(target).id)
end

local function everyone(): { Person }
    local found: { Person } = {}
    for _, player in Players.all() do
        table.insert(found, player)
    end
    for _, character in Characters.all() do
        table.insert(found, character)
    end
    return found
end

local function nearestSeen(drone: Drone.Drone): Person?
    local nearest: Person? = nil
    local nearestDistance = math.huge
    for _, target in everyone() do
        local distance = vector.magnitude(Hunting.entityOf(target).position - drone.body.position)
        if isEnemy(target) and distance < nearestDistance and Hunting.canSee(drone, target) then
            nearest, nearestDistance = target, distance
        end
    end
    return nearest
end

-- Called a few times a second: who the drone is after, and where it
-- last saw them.
function Hunting.update(drone: Drone.Drone, now: number)
    local grudge = drone.angryAt
    if grudge and now < drone.angryUntil and isAlive(grudge) then
        drone.target = grudge
    else
        drone.angryAt = nil
        local current = drone.target
        drone.target = nearestSeen(drone) or (if current and isEnemy(current) then current else nil)
    end
    local target = drone.target
    if target and Hunting.canSee(drone, target) then
        drone.lastSeenAt = Hunting.entityOf(target).position
        drone.lastSeenTime = now
    end
end

-- Whoever shot the drone becomes its target for a while.
function Hunting.provoke(drone: Drone.Drone, attacker: Person?, now: number)
    if attacker and isEnemy(attacker) then
        drone.angryAt = attacker
        drone.angryUntil = now + GRUDGE_SECONDS
    end
end

return Hunting
