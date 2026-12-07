--!strict

-- ============================================================
-- Traitor bots: getting around
-- ============================================================
-- Bots walk the same routes a person would (player:walkTo, which
-- follows Navigation round walls and never off a ledge). They open
-- closed doors in their way with use, the way a player does, and when
-- they've been stuck a moment they go another way.
--
-- They keep out of harm: a beeping charge, a blast, fire that hurt
-- them, and any zone a map or mod tags "no_go" (Zones.add with
-- tags = { "no_go" }), where they never choose to go. While walking
-- they look where they're going, glance at sounds, and now and then
-- look around, so what they notice depends on where they look.
-- ============================================================

local BotAim = require("./bot_aim")
local BotMind = require("./bot_mind")
local BotSenses = require("./bot_senses")
local BotSkill = require("./bot_skill")

type Mind = BotMind.Mind

local STILL: MoveInput = { forward = 0, right = 0, jump = false, run = false, crouch = false }
local NO_GO_TAG = "no_go"
-- A goal this close to the current one is the same goal.
local SAME_GOAL_METERS = 1
local ARRIVED_METERS = 0.8
-- Moving less than this in this long while walking is being stuck.
local STUCK_METERS = 0.4
local STUCK_SECONDS = 2
local ROAM_METERS = 16
local SPOT_ROAM_METERS = 45
local COVER_METERS = 5
local COVER_TRIES = 6
local EYES_ABOVE_FEET = vector.create(0, 1.5, 0)
-- How long a sound draws its look, and a glance around lasts.
local NOISE_LOOK_SECONDS = 1.2
local GLANCE_SECONDS = 0.7
local OPEN_TEXTS = { Open = true, Raise = true }

local BotMoves = {}

BotMoves.STILL = STILL

-- Places worth walking to: where players start.
local spots: { vector } = {}

Messages.listen("map:spawns", function(data: any)
    table.clear(spots)
    for _, point in data.points or {} do
        table.insert(spots, vector.create(point.x, point.y, point.z))
    end
end)

local function flat(direction: vector): vector
    return vector.create(direction.x, 0, direction.z)
end

-- Whether a spot is somewhere the bot is willing to go.
function BotMoves.isSafe(mind: Mind, point: vector): boolean
    local now = Timers.now()
    for _, hazard in mind.hazards do
        if hazard.untilAt > now and vector.magnitude(point - hazard.position) < hazard.radius then
            return false
        end
    end
    for _, zone in Zones.withTag(NO_GO_TAG) do
        if zone:contains(point) then
            return false
        end
    end
    return true
end

-- The hazard it's standing in, if any; old hazards are forgotten.
function BotMoves.hazardAt(mind: Mind, point: vector): vector?
    local now = Timers.now()
    for index = #mind.hazards, 1, -1 do
        local hazard = mind.hazards[index]
        if hazard.untilAt <= now then
            table.remove(mind.hazards, index)
        elseif vector.magnitude(point - hazard.position) < hazard.radius then
            return hazard.position
        end
    end
    return nil
end

-- Notes what the bot is busy with ("roam", "hunt", "cover"), and
-- since when, so plans can tell how long it's been at it.
function BotMoves.doing(mind: Mind, kind: string)
    if mind.goalKind ~= kind then
        mind.goalKind = kind
        mind.goalSince = Timers.now()
    end
end

-- Walks toward a point, unless it's already on its way there.
function BotMoves.go(mind: Mind, bot: ServerPlayer, point: vector, kind: string): boolean
    if BotMoves.isBackingOff(mind) then
        return false
    end
    local goal = mind.goal
    local isSameGoal = goal ~= nil and vector.magnitude(goal - point) < SAME_GOAL_METERS
    if goal == nil or vector.magnitude(goal - point) > 3 then
        mind.goalKind = ""
    end
    BotMoves.doing(mind, kind)
    if isSameGoal and bot.isMoving then
        return true
    end
    local spot = Navigation.closestPoint(point)
    if not spot or not BotMoves.isSafe(mind, spot) then
        return false
    end
    if vector.magnitude(flat(spot - bot.position)) < ARRIVED_METERS then
        mind.goal = spot
        return true
    end
    if bot:moveTo(spot) then
        mind.goal = spot
        return true
    end
    return false
end

function BotMoves.stop(mind: Mind, bot: ServerPlayer)
    if bot.isMoving then
        bot:stopMoving()
    end
    mind.goal = nil
end

function BotMoves.standStill(bot: ServerPlayer)
    if bot.moveInput.right ~= 0 or bot.moveInput.forward ~= 0 or bot.moveInput.jump then
        bot.moveInput = STILL
    end
end

-- Walks to within `meters` of a point; gives back true once there.
function BotMoves.near(mind: Mind, bot: ServerPlayer, point: vector, meters: number, kind: string): boolean
    if vector.magnitude(flat(point - bot.position)) <= meters then
        if mind.goalKind == kind then
            BotMoves.stop(mind, bot)
        end
        return true
    end
    BotMoves.go(mind, bot, point, kind)
    return false
end

local function randomSpot(bot: ServerPlayer): vector
    if #spots > 0 and math.random() < 0.5 then
        local spot = spots[math.random(1, #spots)]
        if vector.magnitude(spot - bot.position) < SPOT_ROAM_METERS then
            return spot
        end
    end
    local angle = math.random() * math.pi * 2
    local reach = ROAM_METERS * (0.4 + math.random() * 0.6)
    return bot.position + vector.create(math.cos(angle), 0, math.sin(angle)) * reach
end

-- Somewhere new to walk to, when it has nothing better to do. A spot
-- picked at random may have no way to it (a roof, a shut-off room), so
-- after three of those it tries the map's own spots, which people are
-- meant to reach.
function BotMoves.roam(mind: Mind, bot: ServerPlayer)
    if mind.goalKind == "roam" and bot.isMoving then
        return
    end
    for _ = 1, 3 do
        if BotMoves.go(mind, bot, randomSpot(bot), "roam") then
            return
        end
    end
    for _ = 1, math.min(3, #spots) do
        if BotMoves.go(mind, bot, spots[math.random(1, #spots)], "roam") then
            return
        end
    end
end

local function turned(direction: vector, degrees: number): vector
    local radians = math.rad(degrees)
    local cos, sin = math.cos(radians), math.sin(radians)
    return vector.create(direction.x * cos - direction.z * sin, 0, direction.x * sin + direction.z * cos)
end

-- Walks `meters` away from a point, straight away or off to a side.
-- Just after getting stuck it tries the sides and back first, starting
-- from one at random, so it doesn't walk into the same wall again.
local FLEE_TURNS = { 0, 40, -40, 80, -80 }
local UNSTUCK_TURNS = { 80, -80, 130, -130, 180, 40, -40 }
local STUCK_MEMORY_SECONDS = 10

function BotMoves.flee(mind: Mind, bot: ServerPlayer, from: vector, meters: number): boolean
    local away = flat(bot.position - from)
    away = if vector.magnitude(away) < 0.1 then vector.create(1, 0, 0) else vector.normalize(away)
    local isUnsticking = Timers.now() - mind.stuckAt < STUCK_MEMORY_SECONDS
    if isUnsticking and mind.goalKind == "flee" and bot.isMoving then
        return true
    end
    local turns = if isUnsticking then UNSTUCK_TURNS else FLEE_TURNS
    local first = if isUnsticking then math.random(1, #turns) else 1
    for step = 0, #turns - 1 do
        local degrees = turns[(first + step - 1) % #turns + 1]
        if BotMoves.go(mind, bot, bot.position + turned(away, degrees) * meters, "flee") then
            return true
        end
    end
    return false
end

-- Whether something at `threat` could see a person standing at spot.
local function isHiddenFrom(spot: vector, threat: vector): boolean
    local eyes = spot + EYES_ABOVE_FEET
    local toward = eyes - threat
    local meters = vector.magnitude(toward)
    if meters < 0.5 or not BotSenses.borrowRay() then
        return false
    end
    local hit = Physics.raycast(threat, toward / meters, { range = meters })
    return hit ~= nil and hit.distance < meters - 0.5
end

-- Somewhere close that the threat can't see, or else away from it.
function BotMoves.takeCover(mind: Mind, bot: ServerPlayer, threat: vector)
    if mind.goalKind == "cover" and bot.isMoving then
        return
    end
    for _ = 1, COVER_TRIES do
        local angle = math.random() * math.pi * 2
        local reach = COVER_METERS * (0.6 + math.random() * 0.6)
        local spot = Navigation.closestPoint(bot.position + vector.create(math.cos(angle), 0, math.sin(angle)) * reach)
        if spot and BotMoves.isSafe(mind, spot) and isHiddenFrom(spot, threat) and BotMoves.go(mind, bot, spot, "cover") then
            return
        end
    end
    BotMoves.flee(mind, bot, threat, COVER_METERS * 2)
end

-- Steps side to side in a fight, like a player dodging.
function BotMoves.strafe(mind: Mind, bot: ServerPlayer, now: number)
    if not BotSkill.current().strafes then
        BotMoves.standStill(bot)
        return
    end
    if now >= mind.strafeUntil then
        mind.strafe = if math.random() < 0.7 then -mind.strafe else mind.strafe
        mind.strafeUntil = now + 0.5 + math.random() * 0.8
        bot.moveInput = { forward = 0, right = mind.strafe, jump = false, run = false, crouch = false }
    end
end

-- ============================================================
-- Looking around, doors, and getting stuck
-- ============================================================

local function nextGlance(mind: Mind, bot: ServerPlayer, now: number)
    local newest = mind.noises[#mind.noises]
    if newest and newest.at > mind.noticedAt and now - newest.at < NOISE_LOOK_SECONDS then
        mind.noticedAt = newest.at
        mind.glance = newest.position - bot.eyePosition
        mind.glanceUntil = now + NOISE_LOOK_SECONDS
    elseif now >= mind.glanceAt then
        local angle = math.random() * math.pi * 2
        mind.glance = vector.create(math.cos(angle), -0.05, math.sin(angle))
        mind.glanceUntil = now + GLANCE_SECONDS
        mind.glanceAt = now + BotSkill.current().glanceSeconds * (0.6 + math.random() * 0.8)
    end
end

-- Where it looks when it isn't aiming at anything.
function BotMoves.lookAround(mind: Mind, bot: ServerPlayer, now: number, seconds: number)
    nextGlance(mind, bot, now)
    local glance = mind.glance
    if glance and now < mind.glanceUntil then
        BotAim.turn(bot, glance, seconds)
        return
    end
    local heading = flat(bot.velocity)
    if vector.magnitude(heading) > 0.5 then
        BotAim.turn(bot, heading, seconds)
    end
end

-- Caught on a door or a corner, a person steps back and to one side
-- before trying again. Walking resumes once the step is done.
local BACK_OFF_SECONDS = 0.5

local function backOff(bot: ServerPlayer)
    local step: MoveInput = { forward = -1, right = if math.random() < 0.5 then -1 else 1, jump = false, run = false, crouch = false }
    bot.moveInput = step
    Timers.after(BACK_OFF_SECONDS, function()
        if bot:isValid() and bot.moveInput == step then
            bot.moveInput = STILL
        end
    end)
end

function BotMoves.isBackingOff(mind: Mind): boolean
    return Timers.now() - mind.stuckAt < BACK_OFF_SECONDS
end

-- Opens a closed door in its way, and goes another way when stuck.
function BotMoves.keepUp(mind: Mind, bot: ServerPlayer, now: number)
    if not bot.isMoving then
        mind.lastSpot, mind.lastSpotAt = bot.position, now
        return
    end
    local ahead = Use.targetOf(bot)
    if ahead and OPEN_TEXTS[ahead.useText or ""] then
        bot.using = true
    end
    if vector.magnitude(bot.position - mind.lastSpot) > STUCK_METERS then
        mind.lastSpot, mind.lastSpotAt = bot.position, now
    elseif now - mind.lastSpotAt > STUCK_SECONDS then
        mind.lastSpotAt = now
        mind.stuckAt = now
        BotMoves.stop(mind, bot)
        mind.goalKind = "stuck"
        backOff(bot)
    end
end

return BotMoves
