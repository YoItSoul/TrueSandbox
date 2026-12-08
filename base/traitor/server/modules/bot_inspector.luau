--!strict

-- ============================================================
-- Traitor bots: the inspector's tools
-- ============================================================
-- A bot inspector shops when the round starts (the tracker dart and
-- the med kit), darts the person it suspects most when they're in
-- sight, and then keeps that person in reach while the mark lasts,
-- as a player would follow the mark on their screen. It sets the med
-- kit down once it's hurt or among others, and heals at it.
--
-- Searching a body tells the inspector how long ago and with what
-- ("traitor:clue"). It thinks back to who it saw holding a gun like
-- that, and says so: "Watch Bea. Cy died to a shotgun."
-- ============================================================

local BotAim = require("./bot_aim")
local BotChat = require("./bot_chat")
local BotEvidence = require("./bot_evidence")
local BotFight = require("./bot_fight")
local BotGear = require("./bot_gear")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotRound = require("./bot_round")
local BotSenses = require("./bot_senses")
local Roles = require("./roles")
local WeaponWords = require("./weapon_words")

type Mind = BotMind.Mind
type Moment = BotFight.Moment
type Sighting = BotMind.Sighting

local DART_METERS = 25
local DART_SUSPICION = 25
local KIT_TAG = "traitor_med_kit"
local HURT_ENOUGH = 75
local HEAL_BELOW = 70
local KIT_AFTER_SECONDS = 20
local FOLLOW_METERS = 12
-- How long it remembers what someone held, for a clue.
local CLUE_MEMORY_SECONDS = 120
local SHOPPING = { "tracker_dart", "med_kit" }
-- Someone unseen this long is worth looking for, for so long, until
-- it's this close to where it last saw them.
local MISSING_SECONDS = 60
local LOOK_GIVE_UP_SECONDS = 30
local LOOKED_METERS = 3

local BotInspector = {}

local function isInspector(bot: ServerPlayer): boolean
    return BotRound.ownRole(bot.matchId) == Roles.INSPECTOR
end

local function shop(mind: Mind, bot: ServerPlayer)
    if mind.hasShopped then
        return
    end
    mind.hasShopped = true
    for _, item in SHOPPING do
        BotGear.buy(bot, item)
    end
end

local function dartSuspect(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local dart = BotGear.find(bot, "tracker_dart")
    if not dart or dart.ammo == 0 then
        return false
    end
    local suspect = BotFight.closestSeen(mind, bot, moment, function(other)
        local isInReach = vector.magnitude(other.position - bot.position) < DART_METERS
        return isInReach and other.matchId ~= mind.tracking and BotEvidence.suspicionOf(mind, other.matchId) >= DART_SUSPICION
    end)
    if not suspect then
        return false
    end
    BotMoves.stop(mind, bot)
    BotAim.shoot(mind, bot, suspect, dart, moment.seconds)
    return true
end

local function kitOf(mind: Mind): ServerEntity?
    local kit = if mind.medKit then Entities.get(mind.medKit) else nil
    return if kit and kit:isValid() then kit else nil
end

local function kitNear(position: vector): number?
    for _, entity in Entities.inRadius(position, 3) do
        if entity:hasTag(KIT_TAG) then
            return entity.id
        end
    end
    return nil
end

local function placeKit(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    if not BotGear.find(bot, "med_kit") then
        return false
    end
    local isAmongOthers = next(mind.inView) ~= nil and BotRound.secondsIn(moment.now) > KIT_AFTER_SECONDS
    if bot.health >= HURT_ENOUGH and not isAmongOthers then
        return false
    end
    local ahead = vector.normalize(vector.create(bot.lookDirection.x, 0, bot.lookDirection.z))
    local floor = bot.position + ahead * 1.2 - vector.create(0, 0.9, 0)
    BotMoves.stop(mind, bot)
    if BotGear.place(bot, "med_kit", floor, moment.seconds) then
        mind.medKit = kitNear(bot.position)
    end
    return true
end

local function heal(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local kit = kitOf(mind)
    if not kit or bot.health >= HEAL_BELOW then
        return false
    end
    if BotMoves.near(mind, bot, kit.position, 1.5, "heal") then
        BotAim.turn(bot, kit.position - bot.eyePosition, moment.seconds)
        bot.using = Use.targetOf(bot) == kit
    end
    return true
end

-- The inspector's part of a think. Gives back true when it took it.
function BotInspector.act(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    if not isInspector(bot) then
        return false
    end
    shop(mind, bot)
    return dartSuspect(mind, bot, moment) or placeKit(mind, bot, moment) or heal(mind, bot, moment)
end

-- Keeps the darted person within reach while the mark lasts.
function BotInspector.follow(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local marked = if mind.tracking and moment.now < mind.trackingUntil then Players.get(mind.tracking) else nil
    if not marked then
        return false
    end
    BotMoves.near(mind, bot, marked.position, FOLLOW_METERS, "follow")
    return true
end

-- Whether someone in the game hasn't been seen lately, never seen
-- included, and isn't a body it knows of.
local function isAnyoneUnaccounted(mind: Mind, bot: ServerPlayer, now: number): boolean
    for _, player in Players.all() do
        local sighting = mind.sightings[player.matchId]
        local isUnseen = sighting == nil or now - sighting.at > MISSING_SECONDS
        if player ~= bot and isUnseen and mind.bodies[player.matchId] == nil then
            return true
        end
    end
    return false
end

-- Walks the map, from spot to spot.
local function roam(mind: Mind, bot: ServerPlayer): boolean
    BotMoves.roam(mind, bot)
    return true
end

-- With nothing else to do, it goes looking for someone it hasn't
-- seen in a while, to where it last saw them, as a player wonders
-- where Bea went, or walks the map when it has nowhere to look.
-- Bodies it passes on the way, it finds.
function BotInspector.lookForMissing(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    if not isInspector(bot) then
        return false
    end
    local goal = mind.goal
    if mind.goalKind == "look_for" and goal then
        if moment.now - mind.goalSince > LOOK_GIVE_UP_SECONDS then
            BotMoves.stop(mind, bot)
            return false
        end
        return not BotMoves.near(mind, bot, goal, LOOKED_METERS, "look_for")
    end
    local missing: Sighting? = nil
    local missingId = ""
    for matchId, sighting in mind.sightings do
        local isLong = moment.now - sighting.at > MISSING_SECONDS and mind.bodies[matchId] == nil
        local isNew = mind.lookedFor[matchId] ~= sighting.at
        if isLong and isNew and (not missing or sighting.at > missing.at) then
            missing, missingId = sighting, matchId
        end
    end
    if not missing then
        return isAnyoneUnaccounted(mind, bot, moment.now) and roam(mind, bot)
    end
    mind.lookedFor[missingId] = missing.at
    return BotMoves.go(mind, bot, missing.position, "look_for")
end

Messages.listen("traitor:tracking", function(data: any)
    local mind = BotMind.get(data.player)
    if mind then
        mind.tracking = data.target
        mind.trackingUntil = Timers.now() + data.seconds
    end
end)

-- ============================================================
-- Clues
-- ============================================================

local function holdersOf(mind: Mind, weapon: string, victim: string): { string }
    local looks = BotSenses.looksOf(weapon)
    local now = Timers.now()
    local holders: { string } = {}
    for matchId, sighting in mind.sightings do
        local isRecent = now - sighting.at < CLUE_MEMORY_SECONDS
        local isAlive = mind.bodies[matchId] == nil
        if isRecent and isAlive and sighting.looks == looks and matchId ~= victim then
            table.insert(holders, matchId)
        end
    end
    return holders
end

-- Who each bot killed itself this round, by bot then victim.
local ownKills: { [string]: { [string]: boolean } } = {}

Messages.listen("traitor:phase", function()
    table.clear(ownKills)
end)

Events.PlayerDied:connect(function(player, hit)
    local attacker: any = if hit then hit.attacker else nil
    if attacker and typeof(attacker) ~= "Character" and BotMind.get(attacker.matchId) then
        local kills = ownKills[attacker.matchId] or {}
        kills[player.matchId] = true
        ownKills[attacker.matchId] = kills
    end
end)

-- A clue says nothing new when it already knows who did it (it saw
-- the killing, or did it itself), and nothing against anyone when the
-- body was a traitor's: whoever shot them is likely on its side.
local function weighClue(mind: Mind, weapon: string, victim: string)
    local aWeapon = WeaponWords.aWeapon(weapon)
    local mine = ownKills[mind.matchId]
    local isKnown = mind.killers[victim] ~= nil or (mine ~= nil and mine[victim] == true)
    if not aWeapon or isKnown or BotRound.foundRoleOf(victim) == Roles.TRAITOR then
        return
    end
    local holders = holdersOf(mind, weapon, victim)
    local isTraitorGun = weapon == "quiet_pistol"
    for _, holder in holders do
        BotEvidence.add(mind, holder, (if #holders == 1 then 50 else 25) * (if isTraitorGun then 1.5 else 1))
    end
    local dead = Players.get(victim)
    local died = `{if dead then dead.name else "They"} died to {aWeapon}.`
    local only = if #holders == 1 then Players.get(holders[1]) else nil
    BotChat.say(mind, if only then `Watch {only.name}. {died}` else died)
end

Messages.listen("traitor:clue", function(data: any)
    local mind = BotMind.get(data.player)
    if mind and type(data.weapon) == "string" and data.weapon ~= "" then
        weighClue(mind, data.weapon, data.matchId)
    end
end)

return BotInspector
