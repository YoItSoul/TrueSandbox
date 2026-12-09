--!strict

-- ============================================================
-- Traitor bots: hiding a body
-- ============================================================
-- After a kill, with nobody about, a traitor bot drags a body that
-- lies in plain view out of the way with the carry tool, the way a
-- careful person would: a few meters off, somewhere the people it saw
-- lately couldn't see, and close to a wall rather than in the middle
-- of a room. It lets go the moment anyone turns up, takes its gun out
-- again, and walks off.
-- ============================================================

local BotAim = require("./bot_aim")
local BotFight = require("./bot_fight")
local BotGear = require("./bot_gear")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotRound = require("./bot_round")
local BotSenses = require("./bot_senses")
local BotSkill = require("./bot_skill")
local BotTraitorClean = require("./bot_traitor_clean")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- Meters and seconds.
local REACH_METERS = 1.6
local DRAG_METERS = 8
local LEAST_DRAG_METERS = 3
local ARRIVED_METERS = 1
local GIVE_UP_SECONDS = 20
local SEEN_LATELY_SECONDS = 30
local WALL_METERS = 1.5
-- How many places round the body it weighs, and how many of the people
-- it saw lately it checks each against.
local CANDIDATES = 8
local WATCHERS = 3
local EYES = vector.create(0, 1.6, 0)
local KNEES = vector.create(0, 0.5, 0)
local LEAVE_METERS = 14
-- Easy bots (boldness 0.3) leave bodies where they fall.
local CAREFUL_BOLDNESS = 0.5

local BotTraitorBodies = {}

-- Where the people it saw lately were, the latest first.
local function watchersOf(mind: Mind, now: number): { vector }
    local seen: { BotMind.Sighting } = {}
    for matchId, sighting in mind.sightings do
        local isOther = not BotWitnesses.isPartner(mind, matchId) and mind.bodies[matchId] == nil
        if isOther and now - sighting.at < SEEN_LATELY_SECONDS then
            table.insert(seen, sighting)
        end
    end
    table.sort(seen, function(first: BotMind.Sighting, second: BotMind.Sighting): boolean
        return first.at > second.at
    end)
    local spots: { vector } = {}
    for index = 1, math.min(WATCHERS, #seen) do
        table.insert(spots, seen[index].position + EYES)
    end
    return spots
end

-- Whether something that stays put is in the way: people and bodies
-- move, so they don't count as cover.
local function isBlocked(from: vector, to: vector): boolean
    local toward = to - from
    local meters = vector.magnitude(toward)
    if meters < 0.5 or not BotSenses.borrowRay() then
        return false
    end
    local hit = Physics.raycast(from, toward / meters, { range = meters })
    if hit == nil or hit.distance >= meters - 0.5 then
        return false
    end
    return hit.entity == nil or Players.fromEntity(hit.entity) == nil
end

local function wallsBeside(point: vector): number
    local walls = 0
    for _, side in { vector.create(1, 0, 0), vector.create(-1, 0, 0), vector.create(0, 0, 1), vector.create(0, 0, -1) } do
        if isBlocked(point + KNEES, point + KNEES + side * WALL_METERS) then
            walls += 1
        end
    end
    return walls
end

-- A spot a few meters from the body that the people it saw lately
-- couldn't see, beside a wall if it can.
local function hidingSpot(mind: Mind, from: vector, now: number): vector?
    local watchers = watchersOf(mind, now)
    local best: vector? = nil
    local bestScore = -math.huge
    local turn = math.random() * math.pi * 2
    for index = 1, CANDIDATES do
        local angle = turn + index / CANDIDATES * math.pi * 2
        local point = Navigation.closestPoint(from + vector.create(math.cos(angle), 0, math.sin(angle)) * DRAG_METERS)
        if not point or vector.magnitude(point - from) < LEAST_DRAG_METERS or not BotMoves.isSafe(mind, point) then
            continue
        end
        local score = wallsBeside(point)
        for _, eyes in watchers do
            score += if isBlocked(eyes, point + KNEES) then 3 else 0
        end
        if score > bestScore then
            best, bestScore = point, score
        end
    end
    return best
end

-- One press of the carry tool: down this think, up the next, the way
-- a click is.
local function click(bot: ServerPlayer)
    bot.triggerDown = not bot.triggerDown
end

-- Taking the gun out again lets go of the body (the carry tool drops
-- what it holds when it's put away).
local function finish(mind: Mind, bot: ServerPlayer)
    local job = mind.hiding
    mind.hiding = nil
    bot.triggerDown = false
    local gun = BotGear.weaponFor(bot, false)
    if gun then
        bot:equip(gun)
    end
    -- Then the blood where it fell, if nobody's about.
    if job and BotTraitorClean.start(mind, bot, Timers.now(), job.from, job.body) then
        return
    end
    if job then
        BotMoves.flee(mind, bot, job.spot or bot.position, LEAVE_METERS)
        BotMoves.doing(mind, "leave")
    end
end

-- Whether a body already lies out of the way: beside a wall, and out
-- of sight of everyone it saw lately.
local function isOutOfTheWay(mind: Mind, body: vector, now: number): boolean
    local spot = Navigation.closestPoint(body) or body
    if wallsBeside(spot) == 0 then
        return false
    end
    for _, eyes in watchersOf(mind, now) do
        if not isBlocked(eyes, spot + KNEES) then
            return false
        end
    end
    return true
end

-- Whether it sets out to hide the body of someone it just killed: when
-- it lies in plain view, nobody's about, and the bot is careful enough
-- to bother (not on easy).
function BotTraitorBodies.start(mind: Mind, bot: ServerPlayer, body: string, now: number): boolean
    local dead = Players.get(body)
    local isCareful = BotSkill.current().boldness >= CAREFUL_BOLDNESS
    if not dead or not isCareful or not BotGear.find(bot, "carry") then
        return false
    end
    local isQuiet = BotWitnesses.isNobodyAround(mind, bot, now)
    if not isQuiet or isOutOfTheWay(mind, BotSenses.bodySpot(dead), now) then
        return false
    end
    mind.hiding = { body = body, since = now, spot = nil, from = BotSenses.bodySpot(dead) }
    return true
end

-- Gives back true while it's busy with a body.
function BotTraitorBodies.think(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local job = mind.hiding
    if not job then
        return false
    end
    local dead = Players.get(job.body)
    local carry = BotGear.find(bot, "carry")
    local isOver = not dead or dead.isAlive or not carry or BotRound.foundRoleOf(job.body) ~= nil
    local isSeen = BotWitnesses.count(mind, bot, nil, moment.now) > 0
    if isOver or isSeen or moment.now - job.since > GIVE_UP_SECONDS or not dead or not carry then
        finish(mind, bot)
        return false
    end
    if not carry.isActive then
        bot.triggerDown = false
        bot:equip(carry)
        return true
    end
    local spot = BotSenses.bodySpot(dead)
    if not bot.held then
        if BotMoves.near(mind, bot, spot, REACH_METERS, "hide") then
            BotAim.turn(bot, spot - bot.eyePosition, moment.seconds)
            click(bot)
        end
        return true
    end
    bot.triggerDown = false
    job.spot = job.spot or hidingSpot(mind, spot, moment.now)
    local hideAt = job.spot
    if not hideAt or BotMoves.near(mind, bot, hideAt, ARRIVED_METERS, "hide") then
        finish(mind, bot)
        return false
    end
    return true
end

return BotTraitorBodies
