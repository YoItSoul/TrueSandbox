--!strict

local Settings = require("./settings")
local Person = require("./person")
local Combat = require("./combat")
local Tuning = require("./tuning")

type Person = Person.Person
type Threat = Person.Threat

-- ============================================================
-- What people decide
-- ============================================================
-- unaware   → hasn't noticed you yet
-- alerted   → knows you're here and watches you
-- fighting  → an armed suspect who chose to shoot it out
-- fleeing   → running away from you
-- complying → kneeling with empty hands
-- held      → a hostage, kneeling in front of whoever holds them
-- cuffed    → done; another mod set this
-- down      → dead

local Minds = {}

function Minds.notice(person: Person, threat: Threat?, now: number)
    if person.state ~= "unaware" then
        return
    end
    person.threat = threat
    person.reactAt = now + Tuning.reactionDelay()
    Person.setState(person, "alerted")
end

-- Run to a reachable spot a few meters off, as far from the threat
-- as we can find.
local function flee(person: Person)
    local character = person.character
    local from = if person.threat then person.threat.position else character.position
    local best: vector? = nil
    local bestDistance = -1
    for _ = 1, 8 do
        local angle = math.random() * math.pi * 2
        local reach = Settings.FLEE_SHORTEST + math.random() * (Settings.FLEE_LONGEST - Settings.FLEE_SHORTEST)
        local wanted = character.position + vector.create(math.cos(angle) * reach, 0, math.sin(angle) * reach)
        local spot = Navigation.closestPoint(wanted)
        local distance = if spot then vector.magnitude(spot - from) else -1
        if spot and distance > bestDistance and Navigation.path(character.position, spot) then
            best, bestDistance = spot, distance
        end
    end
    character:lookAt(nil)
    if best and character:moveTo(best, { run = true }) then
        Person.setState(person, "fleeing")
    end
end

local function giveUp(person: Person, now: number)
    local character = person.character
    Combat.stop(person)
    character:stopMoving()
    character:lookAt(nil)
    local isArmed = #character.inventory > 0
    local mightFake = person.role == "suspect" and isArmed and (person.personality ~= "complier" or person.fakeChance >= 1)
    if mightFake and math.random() < person.fakeChance then
        local wait = Settings.FAKE_WAIT_SHORTEST + math.random() * (Settings.FAKE_WAIT_LONGEST - Settings.FAKE_WAIT_SHORTEST)
        person.fakeUntil = now + wait
    else
        Person.dropWeapons(person)
    end
    Animation.play(character, "kneel_down")
    Timers.after(Settings.KNEEL_SECONDS, function()
        local isKneeling = person.state == "complying" or person.state == "cuffed"
        if character:isValid() and character.isAlive and isKneeling then
            Animation.play(character, "kneel_idle")
            Person.pose(person, if person.state == "cuffed" then Settings.HANDS_BEHIND else Settings.HANDS_ON_HEAD)
        end
    end)
    Person.setState(person, "complying")
end

-- One yell, one roll. Surprise helps; each failed yell wears them down.
local DONE = { complying = true, cuffed = true, down = true, held = true }

function Minds.hearYell(person: Person, from: ServerPlayer, now: number)
    if DONE[person.state] then
        return
    end
    local surprise = if person.state == "unaware" then Settings.SURPRISE_BONUS else 0
    local stunned = if now < person.stunnedUntil then Settings.STUNNED_BONUS else 0
    local gives = math.random() < (1 - person.morale) + surprise + stunned
    person.morale = math.max(0, person.morale - Settings.YELL_WEAR)
    person.threat = from
    if gives then
        giveUp(person, now)
        return
    end
    Minds.notice(person, from, now)
    local isArmed = #person.character.inventory > 0
    local hesitantFights = person.personality == "hesitant" and math.random() < Settings.HESITANT_FIGHT_CHANCE
    local wantsFight = Minds.holdsGround(person) or person.personality == "fighter" or hesitantFights
    if isArmed and person.role == "suspect" and wantsFight then
        Person.setState(person, "fighting")
    elseif person.personality == "runner" or (person.role == "civilian" and person.personality ~= "complier") then
        flee(person)
    end
end

-- Barricaded suspects and hostage-takers stay where they are.
function Minds.holdsGround(person: Person): boolean
    return person.personality == "barricaded" or person.personality == "hostage_taker"
end

-- A hostage is let go once whoever holds them is down, gives up, or
-- is cuffed. They stay kneeling, ready to be secured.
local function thinkHeld(person: Person, people: { [number]: Person })
    local taker = if person.heldBy then people[person.heldBy] else nil
    local isLetGo = not taker or not taker.character:isValid() or taker.state == "down"
        or taker.state == "complying" or taker.state == "cuffed"
    if isLetGo then
        person.heldBy = nil
        Person.setState(person, "complying")
    end
end

local function thinkAlerted(person: Person, now: number)
    local character = person.character
    person.threat = person.threat or Person.seenThreat(person)
    local threat = person.threat
    if threat and Person.isPresent(threat) then
        character:lookAt(threat.eyePosition)
    end
    if now < person.reactAt then
        return
    end
    local isArmed = #character.inventory > 0
    local fights = person.personality == "fighter" or Minds.holdsGround(person)
    if person.role == "suspect" and isArmed and fights then
        Person.setState(person, "fighting")
    elseif person.personality == "runner" then
        flee(person)
    end
end

-- Routes go through doorways, closed or not. When the next step
-- is a closed door, ask the doors mod to open it; if it's locked,
-- give up on this route.
local DOOR_LOOKAHEAD = 1.3

local function openDoorAhead(person: Person)
    local character = person.character
    local goal = character.destination
    if not goal then
        return
    end
    local toward = goal - character.position
    local flat = vector.create(toward.x, 0, toward.z)
    if vector.magnitude(flat) < 0.01 then
        return
    end
    local hit = Physics.raycast(character.eyePosition - vector.create(0, 0.5, 0), vector.normalize(flat), {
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

-- A stun grenade or a beanbag: they flinch and can't do anything for
-- a moment. `by` is who threw or fired it, when that's known: once
-- they come round, that's who they face.
function Minds.stun(person: Person, now: number, by: Threat?)
    if DONE[person.state] then
        return
    end
    person.morale = math.max(0, person.morale - Settings.STUN_WEAR)
    person.stunnedUntil = now + Settings.STUN_SECONDS
    Combat.stop(person)
    person.character:stopMoving()
    Animation.play(person.character, "flinch")
    Minds.notice(person, by, now)
    if by and person.state ~= "complying" and person.state ~= "cuffed" then
        person.threat = by
    end
end

local function recoverFromStun(person: Person, now: number): boolean
    if person.stunnedUntil == 0 then
        return true
    end
    if now < person.stunnedUntil then
        return false
    end
    person.stunnedUntil = 0
    if person.state ~= "complying" and person.state ~= "cuffed" then
        Animation.stop(person.character)
    end
    return true
end

-- A fake surrender: when the wait is over, get up and fight, unless
-- an officer is close enough to be cuffing them.
local function thinkFaking(person: Person, now: number)
    if person.fakeUntil == 0 or now < person.fakeUntil then
        return
    end
    local threat = person.threat
    local isClose = threat ~= nil
        and Person.isPresent(threat)
        and vector.magnitude(threat.position - person.character.position) <= Settings.FAKE_CLOSE_ENOUGH
    if isClose then
        person.fakeUntil = now + 1
        return
    end
    person.fakeUntil = 0
    Animation.stop(person.character)
    Person.pose(person, {})
    Person.setState(person, "fighting")
end

function Minds.think(person: Person, now: number, people: { [number]: Person })
    if person.state == "held" then
        thinkHeld(person, people)
        return
    end
    Person.readOutsideState(person)
    if not recoverFromStun(person, now) then
        return
    end
    if person.character.isMoving then
        openDoorAhead(person)
    end
    local state = person.state
    if state == "unaware" then
        local seen = Person.seenThreat(person)
        if seen then
            Minds.notice(person, seen, now)
        end
    elseif state == "alerted" then
        thinkAlerted(person, now)
    elseif state == "fighting" then
        Combat.think(person, now)
    elseif state == "complying" then
        thinkFaking(person, now)
    elseif state == "fleeing" and not person.character.isMoving then
        Person.setState(person, "alerted")
        person.reactAt = now + Settings.REACTION_LONGEST * 2
    end
end

function Minds.hurt(person: Person, attacker: Threat?, now: number)
    person.morale = math.max(0, person.morale - Settings.HURT_WEAR)
    if person.state == "unaware" then
        Minds.notice(person, attacker, now)
    end
    if person.state ~= "complying" and person.state ~= "cuffed" then
        person.threat = attacker or person.threat
    end
end

function Minds.down(person: Person)
    Combat.stop(person)
    person.character:stopMoving()
    Person.pose(person, {})
    Person.setState(person, "down")
end

return Minds
