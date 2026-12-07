--!strict

-- ============================================================
-- Traitor bots: a traitor's gear
-- ============================================================
-- At the start of the round a traitor bot buys the quiet pistol, and
-- sometimes a decoy; once a kill earns it enough marks, a wall charge.
-- It takes gear out only when nobody is around, since a decoy or a
-- charge in someone's hands gives them away:
--
--   decoy        set down somewhere quiet; its make-believe shots
--                draw people over, away from where it means to strike
--   wall charge  stuck where people come by (a body someone will
--                come to search, or where it saw people lately), then
--                it walks off before it goes off
-- ============================================================

local BotFight = require("./bot_fight")
local BotGear = require("./bot_gear")
local BotHearing = require("./bot_hearing")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotRound = require("./bot_round")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

local DECOY_AFTER_SECONDS = 30
local CHARGE_NEAR_METERS = 7
local CHARGE_PASSED_SECONDS = 40
local PARTNER_CLEAR_METERS = 12
local WALK_OFF_METERS = 18
-- How far its own charge reaches, and how long until it has gone off
-- (20 seconds of beeping, and a moment more).
local OWN_CHARGE_METERS = 10
local OWN_CHARGE_SECONDS = 22
local FEET_BELOW_MIDDLE = vector.create(0, 0.9, 0)

local BotTraitorGear = {}

function BotTraitorGear.shop(mind: Mind, bot: ServerPlayer)
    if not mind.hasShopped then
        mind.hasShopped = true
        BotGear.buy(bot, "quiet_pistol")
        if math.random() < 0.5 then
            BotGear.buy(bot, "decoy")
        end
    elseif not mind.hasBoughtCharge and BotGear.marksOf(bot) >= 2 then
        mind.hasBoughtCharge = true
        BotGear.buy(bot, "wall_charge")
    end
end

local function floorAhead(bot: ServerPlayer): vector
    local look = bot.lookDirection
    local ahead = vector.normalize(vector.create(look.x, 0, look.z) + vector.create(0, 0, 1e-3))
    return bot.position + ahead * 1.4 - FEET_BELOW_MIDDLE
end

-- Where its charge stuck: the charge it owns closest to where it
-- aimed (still turning, it may have stuck a step off), or the aim.
local function ownChargeNear(bot: ServerPlayer, aimed: vector): vector
    local best, bestMeters = aimed, math.huge
    for _, charge in Entities.withTag("traitor_wall_charge") do
        local meters = vector.magnitude(charge.position - aimed)
        if charge.owner == bot and meters < bestMeters then
            best, bestMeters = charge.position, meters
        end
    end
    return best
end

-- Its own charge is somewhere to keep away from until it has gone
-- off, as anyone who set one would.
local function setDown(mind: Mind, bot: ServerPlayer, tool: string, moment: Moment)
    BotMoves.stop(mind, bot)
    BotMoves.doing(mind, "place")
    local spot = floorAhead(bot)
    if BotGear.place(bot, tool, spot, moment.seconds) then
        if tool == "wall_charge" then
            BotHearing.addHazard(mind, ownChargeNear(bot, spot), OWN_CHARGE_METERS, OWN_CHARGE_SECONDS)
        end
        BotMoves.flee(mind, bot, bot.position, WALK_OFF_METERS)
        BotMoves.doing(mind, "leave")
    end
end

local function setDecoy(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local isQuietHere = BotWitnesses.isNobodyAround(mind, bot, moment.now)
    if not BotGear.find(bot, "decoy") or BotRound.secondsIn(moment.now) < DECOY_AFTER_SECONDS or not isQuietHere then
        return false
    end
    setDown(mind, bot, "decoy", moment)
    return true
end

local function partnerNear(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    for _, other in moment.people do
        local isClose = vector.magnitude(other.position - bot.position) < PARTNER_CLEAR_METERS
        if isClose and BotWitnesses.isPartner(mind, other.matchId) then
            return true
        end
    end
    return false
end

-- Whether people come by here: someone was seen close by lately, or
-- a body lies near that someone will come to search.
local function isPassedBy(mind: Mind, bot: ServerPlayer, now: number): boolean
    for _, body in mind.bodies do
        if not body.isFound and vector.magnitude(body.position - bot.position) < CHARGE_NEAR_METERS then
            return true
        end
    end
    for matchId, sighting in mind.sightings do
        local isRecent = now - sighting.at < CHARGE_PASSED_SECONDS
        local isClose = vector.magnitude(sighting.position - bot.position) < CHARGE_NEAR_METERS
        if isRecent and isClose and not BotWitnesses.isPartner(mind, matchId) then
            return true
        end
    end
    return false
end

local function setCharge(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local isUnseen = BotWitnesses.isNobodyAround(mind, bot, moment.now) and not partnerNear(mind, bot, moment)
    if not BotGear.find(bot, "wall_charge") or not isUnseen or not isPassedBy(mind, bot, moment.now) then
        return false
    end
    setDown(mind, bot, "wall_charge", moment)
    return true
end

-- Sets gear down when the moment's right. Gives back true while it's
-- busy doing it.
function BotTraitorGear.use(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    return setCharge(mind, bot, moment) or setDecoy(mind, bot, moment)
end

return BotTraitorGear
