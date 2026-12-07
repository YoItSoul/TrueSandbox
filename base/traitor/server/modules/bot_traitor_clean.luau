--!strict

-- ============================================================
-- Traitor bots: cleaning up after a kill
-- ============================================================
-- After a kill (and after dragging the body away), with nobody about,
-- a careful traitor bot wipes up the blood it can see close by, one
-- patch at a time, the way a player holds use on it
-- (server/evidence.luau). It knows only the marks it saw. It stops the
-- moment anyone could see it, since being seen cleaning is as bad as
-- being seen with the body, and gives up after a while.
-- ============================================================

local BotAim = require("./bot_aim")
local BotFight = require("./bot_fight")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotSkill = require("./bot_skill")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- Meters and seconds.
local NEAR_METERS = 6
local REACH_METERS = 1.2
local GIVE_UP_SECONDS = 20
-- Easy bots (boldness 0.3) leave the blood.
local CAREFUL_BOLDNESS = 0.5

local BotTraitorClean = {}

local function stop(mind: Mind, bot: ServerPlayer)
    mind.cleaning = nil
    bot.using = false
end

-- Whether it sets out to wipe up the blood near a spot: where it
-- stands, or where the body it moved lay.
function BotTraitorClean.start(mind: Mind, bot: ServerPlayer, now: number, around: vector?): boolean
    local center = around or bot.position
    if BotSkill.current().boldness < CAREFUL_BOLDNESS or not BotWitnesses.isNobodyAround(mind, bot, now) then
        return false
    end
    local near: { number } = {}
    for id, mark in mind.evidence do
        if mark.kind == "blood" and vector.magnitude(mark.position - center) <= NEAR_METERS then
            table.insert(near, id)
        end
    end
    if #near == 0 then
        return false
    end
    table.sort(near, function(first: number, second: number): boolean
        local here = bot.position
        return vector.magnitude(mind.evidence[first].position - here) < vector.magnitude(mind.evidence[second].position - here)
    end)
    mind.cleaning = { marks = near, since = now }
    return true
end

-- Gives back true while it's busy cleaning.
function BotTraitorClean.think(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local job = mind.cleaning
    if not job then
        return false
    end
    local isSeen = BotWitnesses.count(mind, bot, nil, moment.now) > 0
    if isSeen or moment.now - job.since > GIVE_UP_SECONDS then
        stop(mind, bot)
        return false
    end
    while job.marks[1] and not mind.evidence[job.marks[1]] do
        table.remove(job.marks, 1)
    end
    local mark = mind.evidence[job.marks[1] or -1]
    if not mark then
        stop(mind, bot)
        return false
    end
    local isThere = BotMoves.near(mind, bot, mark.position, REACH_METERS, "clean")
    if isThere then
        BotAim.turn(bot, mark.position - bot.eyePosition, moment.seconds)
    end
    bot.using = isThere
    return true
end

return BotTraitorClean
