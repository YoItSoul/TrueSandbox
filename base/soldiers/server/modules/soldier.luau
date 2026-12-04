--!strict

local Kinds = require("../../shared/kinds")

-- ============================================================
-- What we remember about each soldier
-- ============================================================
-- Everything here stays on the server. Players see a soldier's body
-- and what it does, never its tactic or whom it's after.

export type Tactic = Kinds.Tactic

-- Whom a soldier fights: a player, or another character.
export type Target = ServerPlayer | Character

-- Where a soldier last knew a target to be, and whether it sees them now.
export type Sighting = {
    who: Target,
    position: vector,
    secondsAgo: number,
    isInSight: boolean,
}

export type Soldier = {
    character: Character,
    tactic: Tactic,
    isFriendly: boolean,
    -- A friendly soldier follows its leader, or holds at holdAt.
    leader: ServerPlayer?,
    holdAt: vector?,
    -- Whom it's after, and where it last knew them to be.
    target: Sighting?,
    -- Fair shooting (modules/combat.luau).
    seenSince: number?,
    reactAt: number,
    aimOffset: vector,
    nextAimRoll: number,
    nextBurstAt: number,
    releaseAt: number?,
    -- What its tactic planned (modules/tactics.luau): where it's going,
    -- where its target was then, and when.
    goal: vector?,
    plannedFrom: vector?,
    plannedAt: number,
    -- A sneaker: since when it's been looked at, and whether it's been
    -- seen for what it is (or hurt), so it stops hiding.
    lookedAtSince: number?,
    isSpotted: boolean,
    -- A rifleman: when it stops peeking, and when it stops ducking.
    peekUntil: number,
    duckUntil: number,
    -- People's armed suspects it has seen: by entity id, where and when.
    suspects: { [number]: { who: Character, position: vector, at: number } },
    -- Which way each target was looking when this soldier or its squad
    -- last saw them, by Soldier.idOf.
    looks: { [string]: vector },
}

local Soldier = {}

local DONE_STATES = { complying = true, cuffed = true, down = true, held = true }

-- Whether a target is still in the game and alive. Players and
-- characters both answer isValid() and isAlive the same way.
function Soldier.isPresent(target: Target?): boolean
    local anyone: any = target
    return anyone ~= nil and anyone:isValid() and anyone.isAlive
end

-- People's suspects aren't on a side of their own, so soldiers can't
-- set a relation with them: an armed suspect who hasn't given up is
-- an enemy to both kinds of soldier.
function Soldier.isArmedSuspect(character: Character): boolean
    local entity = character.entity
    return entity:getValue("people:role") == "suspect"
        and #character.inventory > 0
        and not DONE_STATES[entity:getValue("people:state") :: any]
end

-- The senses check four times a second; whether it sees them is
-- checked now, so a soldier acts on what's in front of it.
local function sightingOf(soldier: Soldier, target: Target): Sighting?
    local memory = soldier.character:memoryOf(target)
    if not memory then
        return nil
    end
    local isInSight = soldier.character:canSee(target)
    return {
        who = target,
        position = if isInSight then target.position else memory.position,
        secondsAgo = if isInSight then 0 else memory.secondsSinceSeen,
        isInSight = isInSight,
    }
end

-- A name for a target that stays the same while they're in the game.
function Soldier.idOf(target: Target): string
    if typeof(target) == "Character" then
        return `character {(target :: Character).entity.id}`
    end
    return `player {(target :: ServerPlayer).matchId}`
end

-- Note any armed suspect in sight, and forget the ones gone too long.
local function watchSuspects(soldier: Soldier, now: number, forgetAfter: number)
    local character = soldier.character
    for _, other in Characters.all() do
        if other.isAlive and Soldier.isArmedSuspect(other) and character:canSee(other) then
            soldier.suspects[other.entity.id] = { who = other, position = other.position, at = now }
        end
    end
    for id, seen in soldier.suspects do
        local isGone = now - seen.at > forgetAfter or not Soldier.isPresent(seen.who) or not Soldier.isArmedSuspect(seen.who)
        if isGone then
            soldier.suspects[id] = nil
        end
    end
end

-- Every enemy this soldier knows of: those its senses (and its squad)
-- noticed, and the armed suspects it saw itself.
function Soldier.sightings(soldier: Soldier, now: number, forgetAfter: number): { Sighting }
    local found: { Sighting } = {}
    for _, target in soldier.character:knownTargets() do
        local sighting = if Soldier.isPresent(target) then sightingOf(soldier, target) else nil
        if sighting then
            table.insert(found, sighting)
        end
    end
    watchSuspects(soldier, now, forgetAfter)
    for _, seen in soldier.suspects do
        local isInSight = now - seen.at < 0.01
        table.insert(found, { who = seen.who, position = seen.position, secondsAgo = now - seen.at, isInSight = isInSight })
    end
    return found
end

-- The enemy to go after: the closest one in sight, or else the one
-- seen most recently.
function Soldier.pickTarget(soldier: Soldier, sightings: { Sighting }): Sighting?
    local from = soldier.character.position
    local best: Sighting? = nil
    local bestScore = math.huge
    for _, sighting in sightings do
        local distance = vector.magnitude(sighting.position - from)
        local score = if sighting.isInSight then distance else 10000 + sighting.secondsAgo
        if score < bestScore then
            best, bestScore = sighting, score
        end
    end
    return best
end

-- What a ray should pass through for a target: a player, or a
-- character's entity.
function Soldier.bodyOf(target: Target): Entity | Player
    if typeof(target) == "Character" then
        return (target :: Character).entity
    end
    return target :: ServerPlayer
end

-- Whether a target is looking this soldier's way: within the angle of
-- where they look, with nothing between their eyes and its eyes.
function Soldier.isLookedAtBy(soldier: Soldier, target: Target, angle: number): boolean
    local eyes = soldier.character.eyePosition
    local toward = eyes - target.eyePosition
    local distance = vector.magnitude(toward)
    if distance <= 0 then
        return true
    end
    local within = vector.dot(toward / distance, target.lookDirection) >= math.cos(math.rad(angle))
    if not within then
        return false
    end
    local hit = Physics.raycast(target.eyePosition, toward / distance, { range = distance, ignore = { Soldier.bodyOf(target) } })
    return hit == nil or hit.entity == soldier.character.entity
end

-- Show which side a soldier is on, so other mods (a HUD, name tags)
-- can tell. Everyone can see it.
local SIDE_KEY = "soldiers:side"

function Soldier.markSide(soldier: Soldier)
    local side = if soldier.isFriendly then "friendly" else "enemy"
    soldier.character.entity:setValue(SIDE_KEY, side, { visibleTo = "everyone" })
end

Soldier.SIDE_KEY = SIDE_KEY

return Soldier
