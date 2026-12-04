--!strict

local Settings = require("./settings")
local Soldier = require("./soldier")
local Combat = require("./combat")

type Soldier = Soldier.Soldier
type Sighting = Soldier.Sighting
type Target = Soldier.Target

-- ============================================================
-- How each soldier fights
-- ============================================================
-- assault   → runs straight at you, firing whenever it sees you
-- flanker   → goes round to your side or back, out of your view, and
--             attacks from there
-- sneaker   → crouches and creeps in only while you look away, freezes
--             when you look its way, and strikes up close
-- rifleman  → holds a spot behind cover, peeks out to fire, and keeps
--             firing at where it last saw you so you stay down
-- friendly  → follows the player who brought it, or holds a spot, and
--             fights whatever it sees there
--
-- Soldiers of a side share a squad, so what one sees, all know: the
-- rifleman pins you down while the flanker goes round.

local Tactics = {}

-- Where a person's eyes and a crouching or standing soldier's eyes
-- are, above where they stand.
local EYES_ABOVE_POSITION = 0.65
local CROUCHED_EYES = 1.0
local STANDING_EYES = 1.6
local ARRIVED = 1.5
local SAME_GOAL = 1

-- ------------------------------------------------------------
-- Moving
-- ------------------------------------------------------------

-- Head for a spot, without asking for a new route every think.
local function goTo(soldier: Soldier, spot: vector, run: boolean)
    local character = soldier.character
    local going = character.destination
    if character.isMoving and going and vector.magnitude(going - spot) < SAME_GOAL then
        return
    end
    character:moveTo(spot, { run = run })
end

-- A spot near the one wanted that a soldier can stand on and get to.
local function reachable(soldier: Soldier, wanted: vector): vector?
    local spot = Navigation.closestPoint(wanted)
    if not spot or vector.magnitude(spot - wanted) > Settings.REACH_SEARCH then
        return nil
    end
    return if Navigation.path(soldier.character.position, spot) then spot else nil
end

local function flat(direction: vector): vector
    local level = vector.create(direction.x, 0, direction.z)
    local length = vector.magnitude(level)
    return if length > 0 then level / length else vector.create(0, 0, -1)
end

-- Turn a level direction around the up axis.
local function turned(direction: vector, degrees: number): vector
    local radians = math.rad(degrees)
    local c, s = math.cos(radians), math.sin(radians)
    return vector.create(direction.x * c + direction.z * s, 0, -direction.x * s + direction.z * c)
end

-- Routes go through doorways, closed or not. When the next step is a
-- closed door, ask the doors mod to open it; if it's locked, stop.
local DOOR_LOOKAHEAD = 1.3

function Tactics.openDoorAhead(soldier: Soldier)
    local character = soldier.character
    local goal = character.destination
    if not goal or not character.isMoving then
        return
    end
    local toward = goal - character.position
    if vector.magnitude(vector.create(toward.x, 0, toward.z)) < 0.01 then
        return
    end
    local hit = Physics.raycast(character.eyePosition - vector.create(0, 0.5, 0), flat(toward), {
        range = DOOR_LOOKAHEAD,
        ignore = { character.entity },
    })
    if not hit or not hit.entity or not hit.entity:hasTag("door") then
        return
    end
    if hit.entity:getValue("locked") == true then
        character:stopMoving()
        return
    end
    local at = character.position
    Messages.post("doors:open", { door = hit.entity.id, x = at.x, y = at.y, z = at.z })
end

-- ------------------------------------------------------------
-- Assault
-- ------------------------------------------------------------

local function assault(soldier: Soldier, sighting: Sighting, now: number)
    local character = soldier.character
    local sees = Combat.engage(soldier, sighting, now)
    local distance = vector.magnitude(sighting.position - character.position)
    if distance > Settings.ASSAULT_CLOSE or not sees then
        goTo(soldier, sighting.position, true)
    elseif character.isMoving then
        character:stopMoving()
    end
    if not sees then
        character:lookAt(nil)
    end
end

-- ------------------------------------------------------------
-- Flanker
-- ------------------------------------------------------------

-- Which way the target looks: what this soldier or a squad mate sees
-- now, or else what one saw last, or nil when nobody has seen them.
local function lookOf(soldier: Soldier, sighting: Sighting, all: { [number]: Soldier }): vector?
    local id = Soldier.idOf(sighting.who)
    local squad = soldier.character.squad
    for _, mate in all do
        local isOurs = mate == soldier or mate.character.squad == squad
        local seen = mate.target
        if isOurs and seen and seen.who == sighting.who and seen.isInSight then
            soldier.looks[id] = flat(sighting.who.lookDirection)
            break
        end
    end
    return soldier.looks[id]
end

-- A spot at the target's side or back, on the side the soldier is
-- already on, so its route goes round rather than across.
local function flankSpot(soldier: Soldier, sighting: Sighting, look: vector): vector?
    local toSoldier = soldier.character.position - sighting.position
    local onSide = if vector.dot(toSoldier, turned(look, 90)) >= 0 then 1 else -1
    for _, extra in { 0, 30, 60 } do
        for _, side in { onSide, -onSide } do
            local direction = turned(look, side * (Settings.FLANK_ANGLE + extra))
            local spot = reachable(soldier, sighting.position + direction * Settings.FLANK_DISTANCE)
            if spot then
                return spot
            end
        end
    end
    return nil
end

local function needsNewFlank(soldier: Soldier, sighting: Sighting, now: number): boolean
    local from = soldier.plannedFrom
    return soldier.goal == nil
        or from == nil
        or vector.magnitude(sighting.position - from) > Settings.FLANK_REPLAN_DISTANCE
        or now - soldier.plannedAt > Settings.FLANK_GIVE_UP_SECONDS
end

local function flanker(soldier: Soldier, sighting: Sighting, now: number, all: { [number]: Soldier })
    local character = soldier.character
    local isCaught = sighting.isInSight and Soldier.isLookedAtBy(soldier, sighting.who, Settings.LOOKED_AT_ANGLE)
    if soldier.isSpotted or isCaught then
        soldier.isSpotted = true
        assault(soldier, sighting, now)
        return
    end
    Combat.stop(soldier)
    if needsNewFlank(soldier, sighting, now) then
        local look = lookOf(soldier, sighting, all)
        if not look and now - soldier.plannedAt < Settings.SIZE_UP_SECONDS then
            -- Turn to see which way they face before choosing a side.
            character:lookAt(sighting.position + vector.create(0, EYES_ABOVE_POSITION, 0))
            return
        end
        -- Never seen them: guess they face this soldier.
        local guess = flat(character.position - sighting.position)
        soldier.goal = flankSpot(soldier, sighting, look or guess)
        soldier.plannedFrom = sighting.position
        soldier.plannedAt = now
    end
    character:lookAt(nil)
    local goal = soldier.goal
    if not goal or vector.magnitude(goal - character.position) < ARRIVED then
        -- Round the side, or nowhere to go round: attack from here.
        soldier.isSpotted = true
        return
    end
    goTo(soldier, goal, true)
end

-- ------------------------------------------------------------
-- Sneaker
-- ------------------------------------------------------------

local function sneaker(soldier: Soldier, sighting: Sighting, now: number)
    local character = soldier.character
    if soldier.isSpotted then
        character.crouching = false
        assault(soldier, sighting, now)
        return
    end
    character.crouching = true
    if Soldier.isLookedAtBy(soldier, sighting.who, Settings.LOOKED_AT_ANGLE) then
        -- Looked at: hold still, and hope.
        Combat.stop(soldier)
        character:stopMoving()
        soldier.lookedAtSince = soldier.lookedAtSince or now
        soldier.isSpotted = now - (soldier.lookedAtSince :: number) >= Settings.SPOTTED_SECONDS
        return
    end
    soldier.lookedAtSince = nil
    local distance = vector.magnitude(sighting.position - character.position)
    if distance <= Settings.STRIKE_DISTANCE and Combat.engage(soldier, sighting, now) then
        character:stopMoving()
        return
    end
    character:lookAt(nil)
    goTo(soldier, sighting.position, false)
end

-- ------------------------------------------------------------
-- Rifleman
-- ------------------------------------------------------------

local function isBlocked(from: vector, to: vector, ignore: { Entity | Player }): boolean
    local toward = to - from
    local distance = vector.magnitude(toward)
    if distance <= 0 then
        return false
    end
    local hit = Physics.raycast(from, toward / distance, { range = distance, ignore = ignore })
    return hit ~= nil and hit.distance < distance - 0.3
end

-- Low cover: from the target's eyes, a soldier crouching at the spot
-- is hidden, and one standing there can see over.
local function isCover(spot: vector, eyes: vector, ignore: { Entity | Player }): boolean
    local low = spot + vector.create(0, CROUCHED_EYES, 0)
    local high = spot + vector.create(0, STANDING_EYES, 0)
    return isBlocked(eyes, low, ignore) and not isBlocked(eyes, high, ignore)
end

local function coverSpot(soldier: Soldier, sighting: Sighting): vector?
    local character = soldier.character
    local eyes = sighting.position + vector.create(0, EYES_ABOVE_POSITION, 0)
    local ignore = { Soldier.bodyOf(sighting.who), character.entity }
    local best: vector? = nil
    local bestDistance = math.huge
    for _ = 1, Settings.COVER_TRIES do
        local angle = math.random() * math.pi * 2
        local reach = math.random() * Settings.COVER_SEARCH
        local wanted = character.position + vector.create(math.cos(angle) * reach, 0, math.sin(angle) * reach)
        local spot = Navigation.closestPoint(wanted)
        local distance = if spot then vector.magnitude(spot - character.position) else math.huge
        if spot and distance < bestDistance and isCover(spot, eyes, ignore) and reachable(soldier, spot) then
            best, bestDistance = spot, distance
        end
    end
    return best
end

-- Peek out to fire, duck back down, and peek again.
local function peekAndDuck(soldier: Soldier, sighting: Sighting, now: number)
    local character = soldier.character
    if now < soldier.duckUntil then
        character.crouching = true
        Combat.stop(soldier)
        return
    end
    if character.crouching then
        character.crouching = false
        soldier.peekUntil = now + Settings.PEEK_SECONDS
    end
    if now >= soldier.peekUntil then
        soldier.duckUntil = now + Settings.DUCK_SECONDS
        return
    end
    if not Combat.engage(soldier, sighting, now) then
        Combat.suppress(soldier, sighting, now)
    end
end

local function rifleman(soldier: Soldier, sighting: Sighting, now: number)
    local character = soldier.character
    local from = soldier.plannedFrom
    local targetMoved = from == nil or vector.magnitude(sighting.position - from) > Settings.FLANK_REPLAN_DISTANCE
    if soldier.goal == nil or targetMoved then
        soldier.goal = coverSpot(soldier, sighting) or character.position
        soldier.plannedFrom = sighting.position
        soldier.plannedAt = now
    end
    local goal = soldier.goal :: vector
    if vector.magnitude(goal - character.position) > ARRIVED then
        character.crouching = false
        Combat.engage(soldier, sighting, now)
        goTo(soldier, goal, true)
        return
    end
    if character.isMoving then
        character:stopMoving()
    end
    peekAndDuck(soldier, sighting, now)
end

-- ------------------------------------------------------------
-- Friendly
-- ------------------------------------------------------------

-- Where a friendly soldier keeps to: where it holds, or its leader.
local function anchorOf(soldier: Soldier): vector?
    local leader = soldier.leader
    if soldier.holdAt then
        return soldier.holdAt
    end
    return if Soldier.isPresent(leader) then (leader :: ServerPlayer).position else nil
end

local function follow(soldier: Soldier)
    local character = soldier.character
    local anchor = anchorOf(soldier)
    if not anchor then
        return
    end
    local distance = vector.magnitude(anchor - character.position)
    if soldier.holdAt then
        if distance > ARRIVED then
            goTo(soldier, anchor, distance > Settings.FOLLOW_RUN)
        end
    elseif distance > Settings.FOLLOW_FAR then
        local back = anchor + flat(character.position - anchor) * Settings.FOLLOW_CLOSE
        goTo(soldier, back, distance > Settings.FOLLOW_RUN)
    elseif distance < Settings.FOLLOW_CLOSE and character.isMoving then
        character:stopMoving()
    end
end

local function friendly(soldier: Soldier, sighting: Sighting?, now: number)
    local character = soldier.character
    local anchor = anchorOf(soldier)
    if not sighting then
        Combat.stop(soldier)
        character:lookAt(nil)
        follow(soldier)
        return
    end
    if Combat.engage(soldier, sighting, now) then
        character:stopMoving()
        return
    end
    -- Out of sight: go after them, but not far from whom it guards.
    local isNear = anchor == nil or vector.magnitude(sighting.position - anchor) <= Settings.LEASH
    character:lookAt(nil)
    if isNear then
        goTo(soldier, sighting.position, true)
    else
        follow(soldier)
    end
end

-- ------------------------------------------------------------
-- Thinking
-- ------------------------------------------------------------

-- Nobody to fight: forget the plan and stand easy.
local function standDown(soldier: Soldier)
    Combat.stop(soldier)
    soldier.goal = nil
    soldier.plannedFrom = nil
    soldier.looks = {}
    soldier.isSpotted = false
    soldier.lookedAtSince = nil
    soldier.character.crouching = soldier.tactic == "sneaker"
    soldier.character:lookAt(nil)
end

function Tactics.think(soldier: Soldier, now: number, all: { [number]: Soldier })
    Tactics.openDoorAhead(soldier)
    local sighting = Soldier.pickTarget(soldier, Soldier.sightings(soldier, now, Settings.MEMORY_SECONDS))
    local wasAfter = if soldier.target then soldier.target.who else nil
    soldier.target = sighting
    if sighting and sighting.who ~= wasAfter then
        Combat.stop(soldier)
        soldier.goal = nil
        soldier.plannedAt = now
    end
    if soldier.tactic == "friendly" then
        friendly(soldier, sighting, now)
    elseif not sighting then
        if wasAfter then
            standDown(soldier)
        end
    elseif soldier.tactic == "flanker" then
        flanker(soldier, sighting, now, all)
    elseif soldier.tactic == "sneaker" then
        sneaker(soldier, sighting, now)
    elseif soldier.tactic == "rifleman" then
        rifleman(soldier, sighting, now)
    else
        assault(soldier, sighting, now)
    end
end

-- Being shot gives a sneaker or a flanker away: it stops hiding and
-- fights.
function Tactics.hurt(soldier: Soldier)
    soldier.isSpotted = true
    soldier.lookedAtSince = nil
end

Tactics.standDown = standDown

return Tactics
