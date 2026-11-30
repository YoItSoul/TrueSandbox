--!strict

local Settings = require("./settings")
local Person = require("./person")
local Tuning = require("./tuning")

type Person = Person.Person

-- ============================================================
-- Fair shooting
-- ============================================================
-- A suspect only shoots at someone they can see right now. They
-- have to react first, they turn at human speed, and their aim
-- starts loose and settles the longer they watch you. Break their
-- line of sight and they start over.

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
    local loosest = Settings.AIM_ERROR_START * Tuning.aimMultiplier()
    return Settings.AIM_ERROR_LEAST + (loosest - Settings.AIM_ERROR_LEAST) * settle
end

local function letGo(person: Person)
    if person.character.triggerDown then
        person.character.triggerDown = false
    end
    person.releaseAt = nil
end

function Combat.stop(person: Person)
    letGo(person)
    person.seenSince = nil
end

local function isAimedAt(person: Person, point: vector): boolean
    local toward = point - person.character.eyePosition
    local length = vector.magnitude(toward)
    return length > 0 and vector.dot(toward / length, person.character.lookDirection) >= ON_TARGET
end

function Combat.think(person: Person, now: number)
    if not Person.isPresent(person.threat) then
        person.threat = Person.seenThreat(person)
    end
    local target = person.threat
    local character = person.character
    if not target or not Person.isPresent(target) then
        Combat.stop(person)
        return
    end
    if not character:canSee(target) then
        Combat.stop(person)
        local lastSeen = person.lastSeenPosition
        local holds = person.personality == "barricaded" or person.personality == "hostage_taker"
        if lastSeen and not holds and not character.isMoving and now - person.lastSeenAt > Settings.SEARCH_AFTER then
            character:lookAt(nil)
            character:moveTo(lastSeen)
            person.lastSeenPosition = nil
        end
        return
    end
    person.lastSeenPosition = target.position
    person.lastSeenAt = now
    if character.isMoving then
        character:stopMoving()
    end
    if not person.seenSince then
        person.seenSince = now
        person.reactAt = now + Tuning.reactionDelay()
    end
    local watched = now - (person.seenSince :: number)
    if now >= person.nextAimRoll then
        person.aimOffset = randomDirection() * aimError(watched)
        person.nextAimRoll = now + AIM_ROLL_SECONDS
    end
    local aimPoint = target.position + vector.create(0, CHEST_HEIGHT, 0) + person.aimOffset
    character:lookAt(aimPoint)
    if now < person.reactAt then
        return
    end
    if person.releaseAt and now >= (person.releaseAt :: number) then
        letGo(person)
        local gap = Settings.BURST_GAP_SHORTEST + math.random() * (Settings.BURST_GAP_LONGEST - Settings.BURST_GAP_SHORTEST)
        person.nextBurstAt = now + gap
    elseif not person.releaseAt and now >= person.nextBurstAt and isAimedAt(person, aimPoint) then
        character.triggerDown = true
        person.releaseAt = now + Settings.BURST_SECONDS
    end
end

return Combat
