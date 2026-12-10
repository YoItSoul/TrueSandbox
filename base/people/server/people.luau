--!strict

local Settings = require("./modules/settings")
local Person = require("./modules/person")
local Minds = require("./modules/minds")
local Topics = require("./modules/topics")

type Person = Person.Person
type Role = Person.Role

-- ============================================================
-- 1. Bringing people in
-- ============================================================
-- Other mods ask for people with a message, so they never need our
-- code. Post "people:spawn" with:
--   x, y, z        where they stand
--   role           "suspect" or "civilian"
--   personality    "complier", "hesitant", "runner", "fighter",
--                  "barricaded" (crouches and holds, never searches), or
--                  "hostage_taker" (holds a hostage in front of them)
--   armed          true to give a suspect a pistol
--   name           what they're called (optional)
--   facing         which way they look, in degrees (optional)
--   morale         0 to 1, to override the personality's (optional)
--   fakes          true to make an armed suspect fake every surrender (optional)
-- We answer with "people:spawned" { entity, role }, so the asking
-- mod can keep track by entity id.

local people: { [number]: Person } = {}
-- People think on the physics step only while there are any (section
-- 2); with none, nothing runs each tick.
local followPeople: () -> ()

local function lookOffset(degrees: number): vector
    local radians = math.rad(degrees)
    return vector.create(-math.sin(radians), 0, -math.cos(radians)) * 5
end

local function isModelLoaded(name: string): boolean
    local mod = string.match(name, "^([%w_]+):")
    return mod == nil or Mod.isLoaded(mod)
end

local function bodyOptions(name: string): CharacterOptions
    local loaded: { string } = {}
    for _, model: string in Settings.BODY_MODELS do
        if isModelLoaded(model) then
            table.insert(loaded, model)
        end
    end
    local fallback = if isModelLoaded(Settings.FALLBACK_BODY) then Settings.FALLBACK_BODY else nil
    return { name = name, model = if #loaded > 0 then loaded[math.random(1, #loaded)] else fallback }
end

type Traits = { morale: number?, fakes: boolean? }

local function remember(character: Character, role: Role, personality: string, data: Traits): Person
    local person: Person = {
        character = character,
        role = role,
        personality = personality,
        morale = if data.morale then math.clamp(data.morale, 0, 1) else Settings.MORALE[personality],
        state = "unaware",
        threat = nil,
        seenSince = nil,
        aimOffset = vector.zero,
        nextAimRoll = 0,
        reactAt = 0,
        nextBurstAt = 0,
        releaseAt = nil,
        stunnedUntil = 0,
        lastSeenPosition = nil,
        lastSeenAt = 0,
        fakeUntil = 0,
        fakeChance = if data.fakes == true then 1 else Settings.FAKE_SURRENDER_CHANCE,
        heldBy = nil,
    }
    character.turnSpeed = Settings.TURN_SPEED
    character.entity:setValue("people:role", role)
    character.entity:setValue(Person.STATE_KEY, "unaware", { visibleTo = "everyone" })
    people[character.entity.id] = person
    followPeople()
    return person
end

-- A hostage-taker brings their hostage: a civilian kneeling just in
-- front of them and to one side, facing the same way. A mod that
-- counts its people can tell the hostage apart, because
-- "people:spawned" says it's an extra.
local function takeHostage(taker: Person, facing: number)
    local forward = lookOffset(facing) / 5
    local right = vector.create(-forward.z, 0, forward.x)
    local spot = taker.character.position + forward * Settings.HOSTAGE_AHEAD + right * Settings.HOSTAGE_ASIDE
    local character = Characters.spawn(spot, bodyOptions("Hostage"))
    character:lookAt(spot + forward * 5)
    local hostage = remember(character, "civilian", "complier", { morale = 0 })
    hostage.heldBy = taker.character.entity.id
    Person.setState(hostage, "held")
    Animation.play(character, "kneel_idle")
    Messages.post("people:spawned", { entity = character.entity.id, role = "civilian", extra = true })
end

local function spawnPerson(data: Topics.PeopleSpawn): Person
    local position = vector.create(data.x, data.y, data.z)
    local role: Role = if data.role == "suspect" then "suspect" else "civilian"
    local asked = data.personality
    local personality = if asked and Settings.MORALE[asked] then asked else "complier"
    local isTaker = role == "suspect" and personality == "hostage_taker"
    local character = Characters.spawn(position, bodyOptions(data.name or (if role == "suspect" then "Suspect" else "Civilian")))
    character.crouching = personality == "barricaded"
    if data.facing then
        character:lookAt(position + lookOffset(data.facing))
    end
    if role == "suspect" and (data.armed or isTaker) then
        local pistol = Weapons.get(Settings.SUSPECT_WEAPON)
        if pistol then
            character:giveWeapon(pistol)
        else
            Log.warn(`Armed suspects carry {Settings.SUSPECT_WEAPON}, but no loaded mod has it, so this one is unarmed.`)
        end
    end
    local person = remember(character, role, personality, data)
    Messages.post("people:spawned", { entity = character.entity.id, role = role })
    if isTaker then
        takeHostage(person, data.facing or 0)
    end
    return person
end

Messages.listen(Topics.PeopleSpawn, function(data: Topics.PeopleSpawn)
    spawnPerson(data)
end)

-- ============================================================
-- 2. Thinking
-- ============================================================

local sinceThought = 0

-- People think on the physics step, a set number of times a second
-- whatever the frame rate. What's left over after a think counts
-- toward the next one, so the beat stays even. How long they take to
-- react, stay stunned, or fake giving up goes by the game's clock,
-- Timers.now().
local tickListener: Connection? = nil

local function everyTick(deltaSeconds: number)
    if next(people) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
        return
    end
    sinceThought += deltaSeconds
    if sinceThought < Settings.THINK_SECONDS then
        return
    end
    sinceThought %= Settings.THINK_SECONDS
    for id, person in people do
        if not person.character:isValid() then
            people[id] = nil
        elseif person.state ~= "down" then
            Minds.think(person, Timers.now(), people)
        end
    end
end

function followPeople()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

-- ============================================================
-- 3. Hearing
-- ============================================================
-- A gunshot alerts everyone within earshot and wears down whoever
-- it was fired near. A yell (any mod can post it as
-- "compliance:yell" { player, x, y, z }) asks everyone near to
-- give up.

-- Everyone still in the game. A character can be removed between
-- thinks, so every loop over people goes through this.
local function present(): { Person }
    local list = {}
    for id, person in people do
        if person.character:isValid() then
            table.insert(list, person)
        else
            people[id] = nil
        end
    end
    return list
end

local function personOf(character: Character): Person?
    return people[character.entity.id]
end

local function hearShot(position: vector, shooter: Person.Threat?)
    for _, person in present() do
        local distance = vector.magnitude(person.character.position - position)
        if distance <= Settings.GUNSHOT_RANGE and person.state ~= "down" then
            person.morale = math.max(0, person.morale - Settings.SHOT_NEAR_WEAR)
            Minds.notice(person, shooter, Timers.now())
        end
    end
end

Events.WeaponFired:connect(function(player)
    hearShot(player.position, player)
end)

Events.CharacterFired:connect(function(character)
    hearShot(character.position, if character.entity:hasTag("officer") then character else nil)
end)

-- Doors make noise too: whoever is close hears a door open.
local function hearNoise(position: vector, range: number, player: ServerPlayer?)
    for _, person in present() do
        if person.state ~= "down" and vector.magnitude(person.character.position - position) <= range then
            Minds.notice(person, player, Timers.now())
        end
    end
end

Messages.listen(Topics.DoorOpened, function(data: Topics.DoorOpened)
    if data.door then
        hearNoise(data.door.position, Settings.DOOR_OPEN_RANGE, data.player)
    end
end)

Messages.listen(Topics.ComplianceYell, function(data: Topics.ComplianceYell)
    local from = data.player
    if not from then
        return
    end
    local position = vector.create(data.x, data.y, data.z)
    for _, person in present() do
        if vector.magnitude(person.character.position - position) <= Settings.YELL_RANGE then
            Minds.hearYell(person, from, Timers.now())
        end
    end
end)

-- A stun grenade ("stun_grenade:bang" { x, y, z, player }) stuns
-- everyone close enough who has a clear line to it, and they turn on
-- whoever threw it.
Messages.listen(Topics.StunGrenadeBang, function(data: Topics.StunGrenadeBang)
    local at = vector.create(data.x, data.y, data.z)
    for _, person in present() do
        local eye = person.character.eyePosition
        local distance = vector.magnitude(eye - at)
        if distance <= Settings.STUN_RANGE and distance > 0 then
            local hit = Physics.raycast(at, (eye - at) / distance, { range = distance })
            if not hit or hit.entity == person.character.entity then
                Minds.stun(person, Timers.now(), data.player)
            end
        end
    end
end)

-- A beanbag ("less_lethal:hit" { entity, player }) stuns whoever it
-- hits, and they turn on whoever fired it.
Messages.listen(Topics.LessLethalHit, function(data: Topics.LessLethalHit)
    local person = if data.entity then people[data.entity.id] else nil
    if person and person.character:isValid() then
        Minds.stun(person, Timers.now(), data.player)
    end
end)

-- ============================================================
-- 4. Getting hurt
-- ============================================================

Events.CharacterDamaged:connect(function(character, _amount, hit)
    local person = personOf(character)
    if not person then
        return
    end
    local attacker: any = if hit then hit.attacker else nil
    local isOfficer = attacker ~= nil and typeof(attacker) == "Character" and (attacker.entity :: Entity):hasTag("officer")
    local threat: Person.Threat? = if attacker and (typeof(attacker) ~= "Character" or isOfficer) then attacker else nil
    Minds.hurt(person, threat, Timers.now())
end)

Events.CharacterDied:connect(function(character)
    local person = personOf(character)
    if person then
        Minds.down(person)
    end
end)

-- ============================================================
-- 5. Kept in map saves
-- ============================================================
-- The spawn menu's map saves ask every mod for what it keeps
-- ("saves:collect") and give it back after a load ("saves:restore"),
-- since only we know what a person is. We keep everyone still up:
-- where they stand and face, their role, personality, name, morale,
-- whether they're armed or fake giving up, and their health. A
-- hostage isn't kept on their own: their hostage-taker brings a new
-- one when loaded back. People loaded back start unaware, as they did
-- the first time.

type Kept = {
    x: number,
    y: number,
    z: number,
    facing: number,
    role: string,
    personality: string,
    name: string,
    morale: number,
    armed: boolean,
    fakes: boolean,
    health: number,
}

local function facingOf(direction: vector): number
    return math.deg(math.atan2(-direction.x, -direction.z))
end

Messages.listen("saves:collect", function(asked: any)
    if type(asked) ~= "table" or type(asked.mods) ~= "table" then
        return
    end
    local kept: { Kept } = {}
    for _, person in people do
        local character = person.character
        if character:isValid() and character.isAlive and person.state ~= "down" and person.heldBy == nil then
            local at = character.position
            table.insert(kept, {
                x = at.x,
                y = at.y,
                z = at.z,
                facing = facingOf(character.lookDirection),
                role = person.role,
                personality = person.personality,
                name = character.name,
                morale = person.morale,
                armed = #character.inventory > 0,
                fakes = person.fakeChance >= 1,
                health = character.health,
            })
        end
    end
    asked.mods.people = { people = kept }
end)

Messages.listen("saves:restore", function(restoring: any)
    if type(restoring) ~= "table" or restoring.mod ~= "people" or type(restoring.state) ~= "table" then
        return
    end
    for _, kept: any in restoring.state.people or {} do
        local x, y, z = tonumber(kept.x), tonumber(kept.y), tonumber(kept.z)
        if x and y and z then
            local person = spawnPerson({
                x = x,
                y = y,
                z = z,
                role = if type(kept.role) == "string" then kept.role else nil,
                personality = if type(kept.personality) == "string" then kept.personality else nil,
                name = if type(kept.name) == "string" then kept.name else nil,
                facing = tonumber(kept.facing),
                morale = tonumber(kept.morale),
                armed = kept.armed == true,
                fakes = kept.fakes == true,
            })
            local health = tonumber(kept.health)
            if health and health > 0 then
                person.character.health = math.min(health, person.character.maxHealth)
            end
        end
    end
end)
