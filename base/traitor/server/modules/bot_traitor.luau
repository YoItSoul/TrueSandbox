--!strict

-- ============================================================
-- Traitor bots: playing a traitor
-- ============================================================
-- A traitor bot plays it like a careful person. It knows the other
-- traitors (its role tells it) and nothing more. Each time it thinks:
--
--   1. Get out of a blast; fight back against anyone shooting it or
--      a partner; call for help; and in the last moments of the round,
--      stop hiding.
--   2. Go after its prey: someone it sees on their own. It walks along
--      with them like anyone would, and waits for its moment: nobody
--      who could see it (bot_witnesses.luau), the prey looking away,
--      and a look behind it first. Then it lines up the shot. If the
--      moment never comes, it lets them go and tries again later.
--      After a kill it drags the body out of sight when nobody's
--      about (bot_traitor_bodies.luau), wipes up the blood
--      (bot_traitor_clean.luau), or walks away from it.
--   3. Use its gear when nobody's around (bot_traitor_gear.luau).
--   4. Otherwise blend in: stay with others, keep off bodies, pick up
--      guns like anyone.
--
-- It talks like anyone, lies when it must, and works with its
-- partners (bot_traitor_talk.luau). It tells them who it's after
-- ("I'm on Bea."), so no two go after the same person.
-- ============================================================

local BotAim = require("./bot_aim")
local BotChat = require("./bot_chat")
local BotFight = require("./bot_fight")
local BotGear = require("./bot_gear")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotRound = require("./bot_round")
local BotSenses = require("./bot_senses")
local BotSkill = require("./bot_skill")
local BotTraitorBodies = require("./bot_traitor_bodies")
local BotTraitorClean = require("./bot_traitor_clean")
local BotTraitorGear = require("./bot_traitor_gear")
local BotTraitorTalk = require("./bot_traitor_talk")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

-- How close it gets before it strikes, by gun.
local STRIKE_METERS: { [string]: number } = { quiet_pistol = 8, secondary = 9, primary = 14, melee = 1.9 }
-- Someone looking this straight at it would see it draw on them; with
-- nobody else about, it walks right up to them instead, closer than
-- this, the way a friend would.
local FACING_COSINE = 0.6
local POINT_BLANK_METERS = 3
-- Out of sight, it goes to where it last saw them, round the corner,
-- and lets them go only once they've been gone a while.
local FOLLOW_METERS = 1.5
local LOSE_PREY_SECONDS = 12
-- A strike that hasn't worked by now (shots that can't reach, a prey
-- behind glass) is called off, and it tries again later.
local STRIKE_GIVE_UP_SECONDS = 8
-- How long it follows someone waiting for its moment, how close it
-- keeps meanwhile (like someone walking along with them), and how far
-- from anyone else they must be to be worth following.
local STALK_SECONDS = 60
local STALK_METERS = 6
local APART_METERS = 8
local LEAVE_BODY_METERS = 18
local AVOID_BODY_METERS = 9
local CHECK_BEHIND_SECONDS = 0.8
-- A look behind counts for the strike only this soon before it.
local CHECKED_BEHIND_FRESH_SECONDS = 1.5
local HURT_RECENTLY_SECONDS = 8
local DESPERATE_METERS = 25
local COMPANY_METERS = 30
local COMPANY_MEMORY_SECONDS = 15
local SEEK_MEMORY_SECONDS = 60
-- Its last look before striking counts anyone this close, and anyone
-- farther off looking right at it (within 25 degrees).
local LAST_LOOK_METERS = 10
local FACING_ITS_WAY_COSINE = math.cos(math.rad(25))
-- Where it last saw someone, once it's this close and they're not
-- there, is no longer worth walking to.
local ARRIVED_METERS = 6

local BotTraitor = {}

-- Who each traitor bot is after, by prey, as traitors would share it
-- on the radio.
local claimed: { [string]: string } = {}

Messages.listen("traitor:phase", function()
    table.clear(claimed)
end)

local isPartner = BotWitnesses.isPartner

-- ============================================================
-- 2. Fighting back
-- ============================================================

local function attackedPartner(mind: Mind, matchId: string, now: number): boolean
    for victim, strike in mind.struck do
        if strike.by == matchId and now - strike.at < HURT_RECENTLY_SECONDS and isPartner(mind, victim) then
            return true
        end
    end
    return false
end

local function threatTo(mind: Mind, bot: ServerPlayer, moment: Moment): ServerPlayer?
    local now = moment.now
    local isBold = BotSkill.current().boldness >= 0.6
    return BotFight.closestSeen(mind, bot, moment, function(other)
        local id = other.matchId
        if isPartner(mind, id) then
            return false
        end
        local hurtAt = mind.hurtBy[id]
        local sawMe = mind.seenAttackingBy[id] ~= nil and isBold
        local isLast = BotWitnesses.isDesperate(now) and vector.magnitude(other.position - bot.position) < DESPERATE_METERS
        return (hurtAt ~= nil and now - hurtAt < HURT_RECENTLY_SECONDS) or sawMe or isLast or attackedPartner(mind, id, now)
    end)
end

-- ============================================================
-- 3. The hunt
-- ============================================================

local function stopHunting(mind: Mind, waitSeconds: number)
    if mind.prey then
        claimed[mind.prey] = nil
    end
    mind.prey = nil
    mind.strikeAt = 0
    mind.retryAt = Timers.now() + waitSeconds
end

local function canHunt(mind: Mind, now: number): boolean
    local blend = math.min(BotSkill.current().blendSeconds, BotRound.length() * 0.12)
    return BotRound.secondsIn(now) >= blend and now >= mind.retryAt
end

local function isTaken(mind: Mind, matchId: string): boolean
    local by = claimed[matchId]
    local hunter = if by and by ~= mind.matchId then Players.get(by) else nil
    return hunter ~= nil and hunter.isAlive
end

-- Whether nobody else it sees is close to them: someone on their own
-- is worth following until the moment comes.
local function isApart(mind: Mind, prey: ServerPlayer, moment: Moment): boolean
    for _, other in moment.people do
        local id = other.matchId
        local isNear = mind.inView[id] and vector.magnitude(other.position - prey.position) < APART_METERS
        if other ~= prey and isNear and not isPartner(mind, id) and id ~= mind.matchId then
            return false
        end
    end
    return true
end

-- Someone seen through glass or across a drop may have no way to them.
-- Such a one is left alone for a while, by this bot.
local UNREACHABLE_SECONDS = 20
local unreachableAt: { [string]: number } = {}

Messages.listen("traitor:phase", function()
    table.clear(unreachableAt)
end)

local function canWalkTo(bot: ServerPlayer, other: ServerPlayer): boolean
    local from = Navigation.closestPoint(bot.position)
    local to = Navigation.closestPoint(other.position)
    return from ~= nil and to ~= nil and Navigation.path(from, to) ~= nil
end

-- Someone it sees on their own, that no partner is after. The
-- inspector, and anyone who accused it, come first.
local function choosePrey(mind: Mind, bot: ServerPlayer, moment: Moment): ServerPlayer?
    local best: ServerPlayer? = nil
    local bestScore = BotWitnesses.WITNESS_METERS
    for _, other in moment.people do
        local id = other.matchId
        if other == bot or not mind.inView[id] or isPartner(mind, id) or isTaken(mind, id) then
            continue
        end
        local isWanted = BotRound.isInspector(id) or mind.rivals[id] == true
        local score = vector.magnitude(other.position - bot.position) * (if isWanted then 0.6 else 1)
        local isOutOfReach = moment.now - (unreachableAt[`{bot.matchId}:{id}`] or -math.huge) < UNREACHABLE_SECONDS
        if score < bestScore and not isOutOfReach and isApart(mind, other, moment) then
            best, bestScore = other, score
        end
    end
    if best and not canWalkTo(bot, best) then
        unreachableAt[`{bot.matchId}:{best.matchId}`] = moment.now
        return nil
    end
    return best
end

local function startHunting(mind: Mind, prey: ServerPlayer, now: number)
    mind.prey = prey.matchId
    mind.preySince = now
    claimed[prey.matchId] = mind.matchId
    BotChat.say(mind, `I'm on {prey.name}.`, true)
end

-- Turns round once before striking, the way a person checks nobody
-- is behind them. Gives back true once it has looked.
local function hasCheckedBehind(mind: Mind, bot: ServerPlayer, prey: ServerPlayer, now: number): boolean
    if now - mind.checkedBehindAt < CHECKED_BEHIND_FRESH_SECONDS then
        return now >= mind.glanceUntil
    end
    mind.checkedBehindAt = now
    mind.glance = bot.position - prey.position
    mind.glanceUntil = now + CHECK_BEHIND_SECONDS
    return false
end

-- Whether someone could see it strike: close by, or farther off and
-- facing its way.
local function couldSee(bot: ServerPlayer, other: ServerPlayer): boolean
    local toward = bot.position - other.position
    local meters = vector.magnitude(toward)
    if meters < LAST_LOOK_METERS then
        return true
    end
    local facing = vector.dot(vector.normalize(other.lookDirection), toward / meters)
    return meters < BotWitnesses.WITNESS_METERS and facing > FACING_ITS_WAY_COSINE
end

-- The last look before it strikes: anyone with a clear line to it who
-- could see, whom its glances may have missed.
local function isAnyoneClose(mind: Mind, bot: ServerPlayer, prey: ServerPlayer, people: { ServerPlayer }): boolean
    for _, other in people do
        local isOther = other ~= bot and other ~= prey and other.isAlive and not isPartner(mind, other.matchId)
        if isOther and couldSee(bot, other) and BotSenses.seesAround(bot, other) then
            return true
        end
    end
    return false
end

-- Whether the prey faces it, as anyone can see which way someone looks.
local function isWatchedBy(prey: ServerPlayer, bot: ServerPlayer, meters: number): boolean
    local toward = bot.position - prey.position
    local isFacing = vector.dot(vector.normalize(prey.lookDirection), toward / math.max(meters, 0.01)) > FACING_COSINE
    return isFacing and meters > POINT_BLANK_METERS
end

local function strike(mind: Mind, bot: ServerPlayer, prey: ServerPlayer, moment: Moment)
    if mind.strikeAt == 0 then
        mind.strikeAt = moment.now
        BotAim.ambush(mind, prey)
    end
    for id in mind.inView do
        if id ~= prey.matchId and not isPartner(mind, id) then
            mind.seenAttackingBy[id] = moment.now
        end
    end
    local weapon = BotGear.weaponFor(bot, true)
    if weapon then
        BotFight.fightWith(mind, bot, prey, weapon, moment)
    end
end

local function closeIn(mind: Mind, bot: ServerPlayer, sighting: BotMind.Sighting, moment: Moment, meters: number)
    BotFight.calmDown(mind, bot)
    BotMoves.near(mind, bot, sighting.position, meters, "hunt")
    local glance = mind.glance
    if glance and moment.now < mind.glanceUntil then
        BotAim.turn(bot, glance, moment.seconds)
    else
        BotAim.turn(bot, sighting.position - bot.position, moment.seconds)
    end
end

-- The prey it knows is dead: drag the body out of sight when nobody's
-- about (bot_traitor_bodies.luau), or else walk off from it.
local function leaveBody(mind: Mind, bot: ServerPlayer, now: number)
    local preyId = mind.prey
    local body = if preyId then mind.bodies[preyId] else nil
    stopHunting(mind, BotSkill.current().retrySeconds * 0.5)
    if preyId and BotTraitorBodies.start(mind, bot, preyId, now) then
        return
    end
    if BotTraitorClean.start(mind, bot, now) then
        return
    end
    if body then
        BotFight.calmDown(mind, bot)
        BotMoves.flee(mind, bot, body.position, LEAVE_BODY_METERS)
        BotMoves.doing(mind, "leave")
    end
end

local function hunt(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local preyId = mind.prey
    local prey = if preyId then Players.get(preyId) else nil
    local sighting = if preyId then mind.sightings[preyId] else nil
    if not preyId or not prey or not sighting then
        return false
    end
    if mind.bodies[preyId] then
        leaveBody(mind, bot, moment.now)
        return true
    end
    local isInView = mind.inView[preyId] == true
    if not isInView and moment.now - sighting.at > LOSE_PREY_SECONDS then
        stopHunting(mind, 3)
        return false
    end
    local isStriking = mind.strikeAt > 0
    if isStriking and moment.now - mind.strikeAt > STRIKE_GIVE_UP_SECONDS then
        stopHunting(mind, BotSkill.current().retrySeconds)
        return false
    end
    if not isStriking and moment.now - mind.preySince > STALK_SECONDS then
        stopHunting(mind, BotSkill.current().retrySeconds * (0.7 + math.random() * 0.6))
        return false
    end
    local isUnseen = BotWitnesses.count(mind, bot, preyId, moment.now) <= BotWitnesses.allowed(moment.now)
    local weapon = BotGear.weaponFor(bot, true)
    local reach = if weapon then STRIKE_METERS[weapon.name] or STRIKE_METERS[weapon.slot] or 10 else 0
    local meters = vector.magnitude(sighting.position - bot.position)
    local isWatched = isInView and isWatchedBy(prey, bot, meters)
    local isReady = isUnseen and meters <= reach and not isWatched
    local isClear = isReady and hasCheckedBehind(mind, bot, prey, moment.now) and not isAnyoneClose(mind, bot, prey, moment.people)
    if isInView and (isStriking or isClear) then
        strike(mind, bot, prey, moment)
    else
        local isWalkingUp = isUnseen and isWatched and meters <= reach
        local keep = if not isInView then FOLLOW_METERS elseif isWalkingUp then POINT_BLANK_METERS - 0.8 else STALK_METERS
        closeIn(mind, bot, sighting, moment, keep)
    end
    return true
end

-- ============================================================
-- 4. Blending in
-- ============================================================

local function nearBody(mind: Mind, bot: ServerPlayer): vector?
    for _, body in mind.bodies do
        if not body.isFound and vector.magnitude(body.position - bot.position) < AVOID_BODY_METERS then
            return body.position
        end
    end
    return nil
end

local function blendIn(mind: Mind, bot: ServerPlayer, moment: Moment)
    if mind.goalKind == "leave" and bot.isMoving then
        return
    end
    local body = nearBody(mind, bot)
    if body then
        BotMoves.flee(mind, bot, body, AVOID_BODY_METERS + 4)
        return
    end
    local pickup = BotGear.wantedPickup(mind, bot, 40)
    if pickup then
        BotGear.take(mind, bot, pickup, moment.seconds)
        return
    end
    -- Once it's ready to strike, it goes looking for people: anyone it
    -- saw in the last minute, however far.
    local isLooking = canHunt(mind, moment.now)
    local memory = if isLooking then SEEK_MEMORY_SECONDS else COMPANY_MEMORY_SECONDS
    local closest: vector? = nil
    local closestMeters = if isLooking then math.huge else COMPANY_METERS
    for id, sighting in mind.sightings do
        local meters = vector.magnitude(sighting.position - bot.position)
        local isAlive = mind.bodies[id] == nil
        local isGoneFromThere = meters < ARRIVED_METERS and not mind.inView[id]
        local isWorthIt = isAlive and not isGoneFromThere and not isPartner(mind, id)
        if isWorthIt and moment.now - sighting.at < memory and meters < closestMeters then
            closest, closestMeters = sighting.position, meters
        end
    end
    local isThere = closest ~= nil and BotMoves.near(mind, bot, closest, 5, "company")
    -- No way to them (a window, a drop): wander instead of standing.
    if not closest or (not isThere and not bot.isMoving) then
        BotMoves.roam(mind, bot)
    end
end

-- ============================================================
-- 5. One think
-- ============================================================

BotTraitor.heard = BotTraitorTalk.heard

function BotTraitor.think(mind: Mind, bot: ServerPlayer, moment: Moment)
    BotTraitorTalk.sayNews(mind)
    if mind.goalKind ~= "place" then
        BotGear.putAway(bot)
    end
    local hazard = BotMoves.hazardAt(mind, bot.position)
    if hazard then
        -- Cornered, any way out beats standing by a charge.
        if not BotMoves.flee(mind, bot, hazard, 10) then
            BotMoves.roam(mind, bot)
        end
        return
    end
    BotTraitorTalk.callForHelp(mind, moment.now)
    local threat = threatTo(mind, bot, moment)
    if threat then
        mind.hiding = nil
        mind.cleaning = nil
        if BotFight.fight(mind, bot, threat, moment) then
            return
        end
    end
    if BotTraitorBodies.think(mind, bot, moment) or BotTraitorClean.think(mind, bot, moment) then
        return
    end
    BotMoves.lookAround(mind, bot, moment.now, moment.seconds)
    if hunt(mind, bot, moment) or BotTraitorTalk.answerHelp(mind, bot, moment) then
        return
    end
    BotFight.calmDown(mind, bot)
    BotGear.reloadWhenCalm(bot)
    BotTraitorGear.shop(mind, bot)
    if BotTraitorGear.use(mind, bot, moment) then
        return
    end
    BotGear.putAway(bot)
    local prey = if canHunt(mind, moment.now) then choosePrey(mind, bot, moment) else nil
    if prey then
        startHunting(mind, prey, moment.now)
    end
    blendIn(mind, bot, moment)
end

return BotTraitor
