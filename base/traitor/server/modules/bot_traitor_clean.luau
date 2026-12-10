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

local Evidence = require("../../shared/evidence")
local BotAim = require("./bot_aim")
local BotFight = require("./bot_fight")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotSenses = require("./bot_senses")
local BotSkill = require("./bot_skill")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- Meters and seconds.
local NEAR_METERS = 6
local REACH_METERS = 1.2
local GIVE_UP_SECONDS = 20
-- Farther than a search reaches (3 m), with room to spare.
local BODY_METERS = 4
-- Easy bots (boldness 0.3) leave the blood.
local CAREFUL_BOLDNESS = 0.5
-- A wipe starts only from a press aimed at the blood, so it presses
-- once it faces the patch. A press that didn't start one (a casing
-- nearer the crosshair took it, say) is let go and made again after
-- this long; a wipe is told about half a second in.
local FACING = math.cos(math.rad(Evidence.CONE_DEGREES * 0.8))
local PRESS_AGAIN_SECONDS = 1.5
-- A body this close to the blood could be in front of the bot as it
-- wipes, and use on a body searches it instead (server/bodies.luau), so
-- the bot stands between the two, this far from the blood, with the
-- body at its back.
local BODY_BEHIND_METERS = 4.5
local STAND_BACK_METERS = 0.9
local STAND_METERS = 0.6

local BotTraitorClean = {}

-- Blood lying by a body stays: pressing use there searches the body
-- (server/bodies.luau), never wipes, and for a body nobody has found
-- it tells everyone. So a careful traitor drags the body off first.
-- Where a body lies now is known to the one who moved it, and is where
-- it was seen otherwise.
local function isByABody(mind: Mind, spot: vector, moved: string?): boolean
    for matchId, body in mind.bodies do
        if matchId == moved then
            continue
        end
        local dead = Players.get(matchId)
        local lies = if dead then BotSenses.bodySpot(dead) else body.position
        if vector.magnitude(lies - spot) <= BODY_METERS then
            return true
        end
    end
    return false
end

-- Where to stand to wipe a mark, and how close to that is close enough.
local function standFor(mind: Mind, mark: vector): (vector, number)
    local nearest: vector? = nil
    local nearestMeters = BODY_BEHIND_METERS
    for matchId, body in mind.bodies do
        local dead = Players.get(matchId)
        local lies = if dead then BotSenses.bodySpot(dead) else body.position
        local meters = vector.magnitude(lies - mark)
        if meters < nearestMeters then
            nearest, nearestMeters = lies, meters
        end
    end
    local toward = if nearest then nearest - mark else vector.zero
    local flatToward = vector.create(toward.x, 0, toward.z)
    if vector.magnitude(flatToward) < 0.1 then
        return mark, REACH_METERS
    end
    return mark + vector.normalize(flatToward) * STAND_BACK_METERS, STAND_METERS
end

local function stop(mind: Mind, bot: ServerPlayer)
    mind.cleaning = nil
    bot.using = false
end

-- Whether it sets out to wipe up the blood near a spot: where it
-- stands, or where the body it moved lay.
-- `moved` is a body it has just dragged away from `around`: the blood
-- where it fell gives away where it was, so it's wiped all the same.
function BotTraitorClean.start(mind: Mind, bot: ServerPlayer, now: number, around: vector?, moved: string?): boolean
    local center = around or bot.position
    if BotSkill.current().boldness < CAREFUL_BOLDNESS or not BotWitnesses.isNobodyAround(mind, bot, now) then
        return false
    end
    local near: { number } = {}
    for id, mark in mind.evidence do
        local isNear = vector.magnitude(mark.position - center) <= NEAR_METERS
        if mark.kind == "blood" and isNear and not isByABody(mind, mark.position, moved) then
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
    mind.cleaning = { marks = near, since = now, pressedOn = nil, pressedAt = 0, isWiping = false }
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
    local stand, closeEnough = standFor(mind, mark.position)
    local isThere = BotMoves.near(mind, bot, stand, closeEnough, "clean")
    local toward = mark.position - bot.eyePosition
    if isThere then
        BotAim.turn(bot, toward, moment.seconds)
    end
    local isFacing = isThere and vector.dot(vector.normalize(toward), bot.lookDirection) >= FACING
    local markId = job.marks[1]
    local isStuck = bot.using and not job.isWiping and moment.now - job.pressedAt > PRESS_AGAIN_SECONDS
    if not isFacing or isStuck then
        bot.using = false
        job.pressedOn = nil
    elseif not bot.using or job.pressedOn ~= markId then
        bot.using = true
        job.pressedOn, job.pressedAt, job.isWiping = markId, moment.now, false
    end
    return true
end

-- The wipe the bot's press started ("traitor:wiping", from
-- server/evidence.luau).
Messages.listen("traitor:wiping", function(data: any)
    local mind = if type(data) == "table" and type(data.player) == "string" then BotMind.get(data.player) else nil
    local job = if mind then mind.cleaning else nil
    if job then
        job.isWiping = true
    end
end)

return BotTraitorClean
