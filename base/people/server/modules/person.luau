--!strict

local Settings = require("./settings")

-- ============================================================
-- What we remember about each person
-- ============================================================
-- Everything here stays on the server. Players see a person's
-- body and what it does, never their morale, whether they're a
-- suspect, or whether they carry a gun until they show it.

export type Role = "suspect" | "civilian"

-- Who a person reacts to: a player, or an officer character (any
-- character another mod tags "officer").
export type Threat = ServerPlayer | Character

export type State = "unaware" | "alerted" | "fighting" | "fleeing" | "complying" | "cuffed" | "down" | "held"

export type Person = {
    character: Character,
    role: Role,
    personality: string,
    morale: number,
    state: State,
    threat: Threat?,
    seenSince: number?,
    aimOffset: vector,
    nextAimRoll: number,
    reactAt: number,
    nextBurstAt: number,
    releaseAt: number?,
    stunnedUntil: number,
    lastSeenPosition: vector?,
    lastSeenAt: number,
    fakeUntil: number,
    fakeChance: number,
    heldBy: number?,
}

local STATE_KEY = "people:state"

local Person = {}

function Person.setState(person: Person, state: State)
    if person.state == state then
        return
    end
    person.state = state
    person.character.entity:setValue(STATE_KEY, state, { visibleTo = "everyone" })
end

-- Another mod may have changed the state value, to cuff someone.
function Person.readOutsideState(person: Person)
    local outside = person.character.entity:getValue(STATE_KEY)
    if outside == "cuffed" and person.state == "complying" then
        person.state = "cuffed"
        person.fakeUntil = 0
        Person.dropWeapons(person)
        Person.pose(person, Settings.HANDS_BEHIND)
    end
end

function Person.pose(person: Person, turns: { [string]: vector })
    person.character:setPose(turns)
end

-- Whatever they carried is taken away. "people:disarmed" says what
-- it was, so another mod can drop it on the floor as evidence.
function Person.dropWeapons(person: Person)
    local character = person.character
    for _, weapon in character.inventory do
        Messages.post("people:disarmed", { entity = character.entity.id, weapon = weapon.id })
        character:removeWeapon(weapon)
    end
end

-- Whether a threat is still in the game and alive. Players and
-- characters both answer isValid() and isAlive the same way.
function Person.isPresent(threat: Threat?): boolean
    local anyone: any = threat
    return anyone ~= nil and anyone:isValid() and anyone.isAlive
end

-- The first living player or officer this person can see right now.
function Person.seenThreat(person: Person): Threat?
    for _, player in Players.all() do
        if player.isAlive and person.character:canSee(player) then
            return player
        end
    end
    for _, officer in Characters.all() do
        if officer.isAlive and officer.entity:hasTag("officer") and person.character:canSee(officer) then
            return officer
        end
    end
    return nil
end

Person.STATE_KEY = STATE_KEY

return Person
