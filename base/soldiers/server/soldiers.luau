--!strict

local Settings = require("./modules/settings")
local Soldier = require("./modules/soldier")
local Tactics = require("./modules/tactics")
local Combat = require("./modules/combat")
local Topics = require("./modules/topics")
local Kinds = require("../shared/kinds")

type Soldier = Soldier.Soldier
type Tactic = Soldier.Tactic

-- ============================================================
-- 1. Who fights whom
-- ============================================================
-- Friendly soldiers are on the players' side; enemy soldiers fight
-- both. Both fight zombies. People's armed suspects aren't on a side,
-- so soldiers pick them out themselves (modules/soldier.luau).

Characters.setRelation(Settings.FRIENDLY_SIDE, "players", "friend")
Characters.setRelation(Settings.ENEMY_SIDE, "players", "enemy")
Characters.setRelation(Settings.ENEMY_SIDE, Settings.FRIENDLY_SIDE, "enemy")
for _, side in Settings.ALSO_ENEMIES do
    Characters.setRelation(Settings.FRIENDLY_SIDE, side, "enemy")
    Characters.setRelation(Settings.ENEMY_SIDE, side, "enemy")
end

-- ============================================================
-- 2. Bringing soldiers in
-- ============================================================
-- Other mods ask for soldiers with a message, so they never need our
-- code. Post "soldiers:spawn" with:
--   x, y, z   where it stands
--   tactic    "friendly", "assault", "flanker", "sneaker", or "rifleman"
--   leader    the player a friendly soldier follows (optional)
--   squad     a squad of its own, instead of its side's (optional)
--   facing    which way it looks, in degrees (optional)
--   name      what it's called (optional)
-- We answer with "soldiers:spawned" { entity, tactic }.

local soldiers: { [number]: Soldier } = {}
-- Soldiers think on the physics step only while there are any
-- (section 4); with none, nothing runs each tick.
local followSoldiers: () -> ()

local function lookOffset(degrees: number): vector
    local radians = math.rad(degrees)
    return vector.create(-math.sin(radians), 0, -math.cos(radians)) * 5
end

local function isLoaded(model: string): boolean
    local mod = string.match(model, "^([%w_]+):")
    return mod ~= nil and Mod.isLoaded(mod)
end

-- Soldier 03 in its side's outfit and color; else the open mannequin
-- tinted the side's color; else the plain body.
local function dress(character: Character, tactic: Tactic)
    local side = if tactic == "friendly" then "friendly" else "enemy"
    if isLoaded(Settings.SOLDIER_BODY) then
        character.body = Settings.SOLDIER_BODY
        for part, choice in Settings.OUTFITS[tactic] do
            character:setPart(part, choice)
        end
        for _, part in Settings.CLOTHES do
            character:setPartColor(part, Settings.COLORS[side])
        end
    elseif isLoaded(Settings.MANNEQUIN_BODY) then
        character.body = Settings.MANNEQUIN_BODY
        character:setPartColor("body", Settings.MANNEQUIN_COLORS[side])
    end
end

local function arm(character: Character, tactic: Tactic)
    local weapon = Weapons.get(Settings.WEAPONS[tactic])
    if not weapon then
        Log.warn(`Soldiers carry {Settings.WEAPONS[tactic]}, but no loaded mod has it, so this one is unarmed.`)
        return
    end
    local given = character:giveWeapon(weapon)
    given.reserveAmmo = Settings.RESERVE_AMMO
    character:equip(given)
end

local function senses(character: Character, isFriendly: boolean, squad: string?)
    character.side = if isFriendly then Settings.FRIENDLY_SIDE else Settings.ENEMY_SIDE
    character.squad = squad or (if isFriendly then Settings.FRIENDLY_SQUAD else Settings.ENEMY_SQUAD)
    character.sightRange = Settings.SIGHT_RANGE
    character.viewAngle = Settings.VIEW_ANGLE
    character.hearingRange = Settings.HEARING_RANGE
    character.memorySeconds = Settings.MEMORY_SECONDS
    character.turnSpeed = Settings.TURN_SPEED
end

-- Friendly soldiers take orders by use: press use on one to have it
-- hold where it stands, and again to have it follow you.
local function showOrder(soldier: Soldier)
    local entity = soldier.character.entity
    entity.usable = true
    entity.useText = if soldier.holdAt then "Follow me" else "Hold here"
end

local function remember(character: Character, tactic: Tactic, leader: ServerPlayer?): Soldier
    local soldier: Soldier = {
        character = character,
        tactic = tactic,
        isFriendly = tactic == "friendly",
        leader = leader,
        holdAt = nil,
        target = nil,
        seenSince = nil,
        reactAt = 0,
        aimOffset = vector.zero,
        nextAimRoll = 0,
        nextBurstAt = 0,
        releaseAt = nil,
        goal = nil,
        plannedFrom = nil,
        plannedAt = 0,
        lookedAtSince = nil,
        isSpotted = false,
        peekUntil = 0,
        duckUntil = 0,
        suspects = {},
        looks = {},
    }
    soldiers[character.entity.id] = soldier
    followSoldiers()
    Soldier.markSide(soldier)
    if soldier.isFriendly then
        -- People's suspects see friendly soldiers the way they see officers.
        character.entity:addTag("officer")
        showOrder(soldier)
    end
    return soldier
end

local function spawnSoldier(at: vector, tactic: Tactic, options: Topics.SoldierSpawn?): Soldier
    local character = Characters.spawn(at, {
        name = if options and options.name then options.name else Settings.NAMES[tactic],
        health = Settings.HEALTH,
    })
    dress(character, tactic)
    senses(character, tactic == "friendly", if options then options.squad else nil)
    arm(character, tactic)
    character.crouching = tactic == "sneaker"
    if options and options.facing then
        character:lookAt(at + lookOffset(options.facing :: number))
    end
    local soldier = remember(character, tactic, if options then options.leader else nil)
    Messages.post("soldiers:spawned", { entity = character.entity.id, tactic = tactic })
    return soldier
end

Messages.listen(Topics.SoldierSpawn, function(data: Topics.SoldierSpawn)
    local tactic: Tactic = if Kinds.isTactic(data.tactic) then data.tactic :: any else "assault"
    spawnSoldier(vector.create(data.x, data.y, data.z), tactic, data)
end)

-- The spawn menu spawns a rifle where you aim (shared/kinds.luau);
-- the soldier stands there in its place. A friendly one follows
-- whoever spawned it, and an enemy one turns to face them.
for _, tactic in Kinds.TACTICS do
    Entities.define(tactic, {
        model = Kinds.STAND_IN,
        frozen = true,
        onSpawned = function(standIn)
            local at = standIn.position
            local owner = standIn.owner
            standIn:destroy()
            local soldier = spawnSoldier(at, tactic, nil)
            if not owner then
                return
            end
            if soldier.isFriendly then
                soldier.leader = owner
                local away = at - owner.position
                soldier.character:lookAt(at + vector.create(away.x, 0, away.z))
            else
                soldier.character:lookAt(owner.eyePosition)
            end
        end,
    })
end
Kinds.listInSpawnMenu()

-- ============================================================
-- 3. Orders
-- ============================================================
-- "soldiers:order" { entity, order, player?, x?, y?, z? }:
--   "follow"   a friendly soldier follows player
--   "hold"     it holds where it stands, or at x, y, z
--   a tactic   an enemy soldier fights that way from now on

local function order(soldier: Soldier, what: string, player: ServerPlayer?, at: vector?)
    if what == "follow" and soldier.isFriendly then
        soldier.holdAt = nil
        soldier.leader = player or soldier.leader
        showOrder(soldier)
    elseif what == "hold" and soldier.isFriendly then
        soldier.holdAt = at or soldier.character.position
        soldier.character:stopMoving()
        showOrder(soldier)
    elseif Kinds.isTactic(what) and what ~= "friendly" and not soldier.isFriendly then
        soldier.tactic = what :: any
        Tactics.standDown(soldier)
    end
end

Messages.listen(Topics.SoldierOrder, function(data: Topics.SoldierOrder)
    local soldier = if data.entity then soldiers[data.entity.id] else nil
    if not soldier then
        return
    end
    local at = if data.x and data.y and data.z then vector.create(data.x, data.y, data.z) else nil
    order(soldier, data.order, data.player, at)
end)

Events.PlayerUsed:connect(function(player, used)
    local soldier = if used then soldiers[used.id] else nil
    if soldier and soldier.isFriendly then
        order(soldier, if soldier.holdAt then "follow" else "hold", player, nil)
    end
end)

-- ============================================================
-- 4. Thinking
-- ============================================================
-- Soldiers think on the physics step, a set number of times a second
-- whatever the frame rate, going by the game's clock, Timers.now().

local sinceThought = 0

local tickListener: Connection? = nil

local function everyTick(deltaSeconds: number)
    if next(soldiers) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
        return
    end
    sinceThought += deltaSeconds
    if sinceThought < Settings.THINK_SECONDS then
        return
    end
    sinceThought %= Settings.THINK_SECONDS
    local now = Timers.now()
    for id, soldier in soldiers do
        if not soldier.character:isValid() then
            soldiers[id] = nil
        elseif soldier.character.isAlive then
            Tactics.think(soldier, now, soldiers)
        end
    end
end

function followSoldiers()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

-- ============================================================
-- 5. Getting hurt
-- ============================================================

Events.CharacterDamaged:connect(function(character)
    local soldier = soldiers[character.entity.id]
    if soldier then
        Tactics.hurt(soldier)
    end
end)

Events.CharacterDied:connect(function(character)
    local soldier = soldiers[character.entity.id]
    if soldier then
        Combat.stop(soldier)
        character:stopMoving()
        character.entity.usable = false
        soldiers[character.entity.id] = nil
    end
end)

-- ============================================================
-- 6. Kept in map saves
-- ============================================================
-- The spawn menu's map saves ask every mod for what it keeps
-- ("saves:collect") and give it back after a load ("saves:restore"),
-- since only we know what a soldier is. We keep each living
-- soldier's place, which way it faces, its tactic, name, squad, and
-- health, and a friendly one's order: where it holds, or whom it
-- follows (by account, or "host"). A soldier loaded back goes on as
-- it was; a friendly one follows its leader again once they're in.

local HOST = "host"

type Kept = {
    x: number,
    y: number,
    z: number,
    facing: number,
    tactic: string,
    name: string,
    squad: string,
    health: number,
    hold: { number }?,
    leader: string?,
}

local function facingOf(direction: vector): number
    return math.deg(math.atan2(-direction.x, -direction.z))
end

local function whoIs(player: ServerPlayer?): string?
    if not player then
        return nil
    end
    return player.accountId or (if player.isHost then HOST else nil)
end

local function isWho(player: ServerPlayer, who: string): boolean
    return (player.accountId ~= nil and player.accountId == who) or (who == HOST and player.isHost)
end

-- Friendly soldiers loaded back whose leader isn't in yet.
local waitingLeaders: { [Soldier]: string } = {}

Messages.listen("saves:collect", function(asked: any)
    if type(asked) ~= "table" or type(asked.mods) ~= "table" then
        return
    end
    local kept: { Kept } = {}
    for _, soldier in soldiers do
        local character = soldier.character
        if character:isValid() and character.isAlive then
            local at = character.position
            local hold = soldier.holdAt
            table.insert(kept, {
                x = at.x,
                y = at.y,
                z = at.z,
                facing = facingOf(character.lookDirection),
                tactic = soldier.tactic,
                name = character.name,
                squad = character.squad or "",
                health = character.health,
                hold = if hold then { hold.x, hold.y, hold.z } else nil,
                leader = whoIs(soldier.leader),
            })
        end
    end
    asked.mods.soldiers = { soldiers = kept }
end)

-- A friendly soldier loaded back follows its leader again once
-- they're in.
local function findLeader(player: ServerPlayer)
    for soldier, who in waitingLeaders do
        if not soldier.character:isValid() then
            waitingLeaders[soldier] = nil
        elseif isWho(player, who) then
            order(soldier, "follow", player, nil)
            waitingLeaders[soldier] = nil
        end
    end
end

Events.PlayerJoined:connect(findLeader)

Messages.listen("saves:restore", function(restoring: any)
    if type(restoring) ~= "table" or restoring.mod ~= "soldiers" or type(restoring.state) ~= "table" then
        return
    end
    for _, kept: any in restoring.state.soldiers or {} do
        local x, y, z = tonumber(kept.x), tonumber(kept.y), tonumber(kept.z)
        if x and y and z then
            local tactic: Tactic = if Kinds.isTactic(kept.tactic) then kept.tactic else "assault"
            local soldier = spawnSoldier(vector.create(x, y, z), tactic, {
                x = x,
                y = y,
                z = z,
                name = if type(kept.name) == "string" then kept.name else nil,
                squad = if type(kept.squad) == "string" and kept.squad ~= "" then kept.squad else nil,
                facing = tonumber(kept.facing),
            })
            local health = tonumber(kept.health)
            if health and health > 0 then
                soldier.character.health = math.min(health, soldier.character.maxHealth)
            end
            local hold = kept.hold
            if type(hold) == "table" and tonumber(hold[1]) and tonumber(hold[2]) and tonumber(hold[3]) then
                order(soldier, "hold", nil, vector.create(tonumber(hold[1]) :: number, tonumber(hold[2]) :: number, tonumber(hold[3]) :: number))
            elseif type(kept.leader) == "string" then
                waitingLeaders[soldier] = kept.leader
            end
        end
    end
    for _, player in Players.all() do
        findLeader(player)
    end
end)


