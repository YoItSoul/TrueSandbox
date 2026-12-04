--!strict

local Settings = require("./settings")
local Soldier = require("./soldier")

type Soldier = Soldier.Soldier
type Sighting = Soldier.Sighting

-- ============================================================
-- Fair shooting
-- ============================================================
-- The same rules as People's suspects. A soldier only shoots at
-- someone it can see right now. It has to react first, it turns at
-- human speed, and its aim starts loose and settles the longer it
-- watches you. Break its line of sight and it starts over. It never
-- fires with a friend in the way.
--
-- A rifleman is the one exception: for a few seconds after it loses
-- sight of you, it keeps firing, loosely, at the spot it last saw you,
-- to keep you behind your cover (Combat.suppress).

local Combat = {}

local CHEST_HEIGHT = 0.35
local ON_TARGET = 0.97
local AIM_ROLL_SECONDS = 0.35

local function randomDirection(): vector
    local direction = vector.create(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
    local length = vector.magnitude(direction)
    return if length > 0 then direction / length else vector.create(0, 1, 0)
end

local function aimError(watchedSeconds: number): number
    local settle = math.exp(-watchedSeconds / Settings.AIM_SETTLE_SECONDS)
    return Settings.AIM_ERROR_LEAST + (Settings.AIM_ERROR_START - Settings.AIM_ERROR_LEAST) * settle
end

function Combat.reactionDelay(): number
    return Settings.REACTION_SHORTEST + math.random() * (Settings.REACTION_LONGEST - Settings.REACTION_SHORTEST)
end

local function letGo(soldier: Soldier)
    if soldier.character.triggerDown then
        soldier.character.triggerDown = false
    end
    soldier.releaseAt = nil
end

-- Stop shooting, and start over on reacting and aiming.
function Combat.stop(soldier: Soldier)
    letGo(soldier)
    soldier.seenSince = nil
end

local function isAimedAt(soldier: Soldier, point: vector): boolean
    local toward = point - soldier.character.eyePosition
    local length = vector.magnitude(toward)
    return length > 0 and vector.dot(toward / length, soldier.character.lookDirection) >= ON_TARGET
end

-- Whether someone stands across the line of fire, closer than the point.
local CLEARANCE = 0.6

local function isAcross(from: vector, point: vector, person: Soldier.Target): boolean
    local line = point - from
    local length = vector.magnitude(line)
    local along = vector.dot(person.position - from, line / length)
    if along <= 0 or along >= length then
        return false
    end
    local closest = from + line / length * along
    local body = person.position + vector.create(0, CHEST_HEIGHT, 0)
    return vector.magnitude(body - closest) < CLEARANCE
end

-- Whether a shot at the point would go through a friend first: a
-- player or a character this soldier counts as a friend.
local function isFriendInTheWay(soldier: Soldier, point: vector): boolean
    local character = soldier.character
    local from = character.eyePosition
    if vector.magnitude(point - from) <= 0 then
        return false
    end
    for _, player in Players.all() do
        if player.isAlive and character:relationTo(player) == "friend" and isAcross(from, point, player) then
            return true
        end
    end
    for _, other in Characters.all() do
        local isFriend = other ~= character and other.isAlive and character:relationTo(other) == "friend"
        if isFriend and isAcross(from, point, other) then
            return true
        end
    end
    return false
end

-- Keep the gun loaded: a soldier never runs out, but it reloads.
local function keepLoaded(soldier: Soldier)
    local weapon = soldier.character.activeWeapon
    if not weapon then
        return
    end
    if weapon.reserveAmmo < Settings.RESERVE_AMMO / 2 then
        weapon.reserveAmmo = Settings.RESERVE_AMMO
    end
    if weapon.ammo == 0 then
        soldier.character:reload()
    end
end

-- Bursts: press the trigger for a moment once the aim is on, let go,
-- and wait a little before the next.
local function fireAt(soldier: Soldier, aimPoint: vector, now: number)
    if soldier.releaseAt and now >= (soldier.releaseAt :: number) then
        letGo(soldier)
        local gap = Settings.BURST_GAP_SHORTEST + math.random() * (Settings.BURST_GAP_LONGEST - Settings.BURST_GAP_SHORTEST)
        soldier.nextBurstAt = now + gap
    elseif not soldier.releaseAt and now >= soldier.nextBurstAt and isAimedAt(soldier, aimPoint) then
        if isFriendInTheWay(soldier, aimPoint) then
            return
        end
        keepLoaded(soldier)
        soldier.character.triggerDown = true
        soldier.releaseAt = now + Settings.BURST_SECONDS
    end
end

local function rollAim(soldier: Soldier, now: number, looseness: number)
    if now < soldier.nextAimRoll then
        return
    end
    local watched = now - (soldier.seenSince or now)
    local moving = if soldier.character.isMoving then Settings.MOVING_AIM else 1
    soldier.aimOffset = randomDirection() * aimError(watched) * moving * looseness
    soldier.nextAimRoll = now + AIM_ROLL_SECONDS
end

-- Look at and shoot a target the soldier sees right now. Gives false,
-- and stops shooting, when it can't see them.
function Combat.engage(soldier: Soldier, sighting: Sighting, now: number): boolean
    local character = soldier.character
    local target = sighting.who
    if not Soldier.isPresent(target) or not character:canSee(target) then
        Combat.stop(soldier)
        return false
    end
    if not soldier.seenSince then
        soldier.seenSince = now
        soldier.reactAt = math.max(soldier.reactAt, now + Combat.reactionDelay())
    end
    rollAim(soldier, now, 1)
    local aimPoint = target.position + vector.create(0, CHEST_HEIGHT, 0) + soldier.aimOffset
    character:lookAt(aimPoint)
    if now >= soldier.reactAt then
        fireAt(soldier, aimPoint, now)
    end
    return true
end

-- Fire at where a target was last seen, loosely, for a while after
-- losing sight of them. Gives false once that's over.
function Combat.suppress(soldier: Soldier, sighting: Sighting, now: number): boolean
    if sighting.secondsAgo > Settings.SUPPRESS_SECONDS then
        letGo(soldier)
        return false
    end
    rollAim(soldier, now, Settings.SUPPRESS_AIM)
    local aimPoint = sighting.position + vector.create(0, CHEST_HEIGHT, 0) + soldier.aimOffset
    soldier.character:lookAt(aimPoint)
    fireAt(soldier, aimPoint, now)
    return true
end

return Combat
