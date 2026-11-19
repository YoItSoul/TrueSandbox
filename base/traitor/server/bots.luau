--!strict

-- ============================================================
-- Traitor: bots for trying the mode alone
-- ============================================================
-- Off unless a server or a mod turns it on:
--
--   Messages.post("traitor:setup", { fillWithBots = true })
--
-- Then bots fill the game up to leastPlayers while there are too few
-- people, as many as the server takes (most_bots in server.toml). When
-- someone joins and there are enough without a bot, one bot leaves to
-- make room. To the rest of the mode a bot is an ordinary player: it's
-- dealt a role, dies, and comes back like anyone (Players.addBot).
--
-- They're simple on purpose. Each wanders to places it can walk to,
-- takes a gun lying near it, and shoots at someone it can see: anyone
-- while warming up, and during a round, the crew if it's a traitor and
-- whoever last hurt it if it's not. They're for trying the mode, not
-- for playing against.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")
local Settings = require("./modules/settings")

-- fillWithBots and leastPlayers, changed with "traitor:setup".
local settings = Settings.values

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

-- How often each bot looks around and decides, in seconds.
local THINK_SECONDS = 0.2
-- How far a bot sees, and how wide: someone is in view when the
-- direction to them is at most about 65 degrees from where it looks.
local SIGHT_METERS = 40
local SIGHT_COSINE = 0.4
-- How far a bot goes for a gun.
local GUN_SEARCH_METERS = 25
-- How far a bot wanders at a time, at most, and how near a gun must
-- still be to where it last walked for the bot to count as stuck there.
local WANDER_METERS = 12
local GOAL_SLACK_METERS = 0.5
-- How far from the middle of someone a bot's aim can be, so it misses
-- sometimes, and how many looks someone stays in sight before it fires.
local AIM_SPREAD_METERS = 0.35
local REACTION_THINKS = 2
local PICKUP_TAG = "traitor_pickup"
local MAKE_ROOM = "Someone joined, so this bot made room"

type BotState = { seenFor: number, goal: vector?, hurtBy: string? }

-- This mode's own bots, by matchId. Bots other mods add are left alone.
local mine: { [string]: BotState } = {}
local phase = Shared.WAITING

Messages.listen("traitor:phase", function(data: any)
    phase = data.phase
end)

-- ============================================================
-- 2. Filling the game
-- ============================================================

local function countMine(): number
    local count = 0
    for _ in mine do
        count += 1
    end
    return count
end

local function botsOnServer(): number
    local count = 0
    for _, player in Players.all() do
        if player.isBot then
            count += 1
        end
    end
    return count
end

local function sendOneAway()
    local matchId = next(mine)
    if matchId == nil then
        return
    end
    mine[matchId] = nil
    local bot = Players.get(matchId)
    if bot then
        bot:kick(MAKE_ROOM)
    end
end

-- Enough bots to reach leastPlayers, never more than the server takes.
local function fill()
    local own = countMine()
    local others = Players.count() - own
    local wanted = if settings.fillWithBots then math.max(settings.leastPlayers - others, 0) else 0
    local room = Players.mostBots() - botsOnServer()
    for _ = 1, math.min(wanted - own, room) do
        mine[Players.addBot().matchId] = { seenFor = 0 }
    end
    for _ = 1, own - wanted do
        sendOneAway()
    end
end

-- A moment later, so whoever is leaving is gone from Players.all().
local function fillSoon()
    Timers.after(0, fill)
end

Settings.watch(function(names)
    if table.find(names, "fillWithBots") or table.find(names, "leastPlayers") then
        fill()
    end
end)

Events.PlayerJoined:connect(function(player)
    if not player.isBot then
        fillSoon()
    end
end)

Events.PlayerLeft:connect(function(player)
    mine[player.matchId] = nil
    fillSoon()
end)

-- ============================================================
-- 3. Who a bot shoots at
-- ============================================================

local function isEnemy(bot: ServerPlayer, other: ServerPlayer): boolean
    if phase == Shared.WARM_UP then
        return true
    end
    if phase ~= Shared.PLAYING then
        return false
    end
    if Roles.of(bot.matchId) == Roles.TRAITOR then
        local theirs = Roles.of(other.matchId)
        return theirs ~= nil and Roles.sideOf(theirs) ~= Roles.TRAITOR
    end
    return mine[bot.matchId].hurtBy == other.matchId
end

-- In front of the bot, close enough, and nothing in the way.
local function canSee(bot: ServerPlayer, other: ServerPlayer): boolean
    local toward = other.eyePosition - bot.eyePosition
    local meters = vector.magnitude(toward)
    if meters < 0.01 or meters > SIGHT_METERS then
        return false
    end
    local direction = toward / meters
    if vector.dot(direction, bot.lookDirection) < SIGHT_COSINE then
        return false
    end
    local hit = Physics.raycast(bot.eyePosition, direction, { range = meters, ignore = { bot } })
    return hit == nil or (hit.entity ~= nil and Players.fromEntity(hit.entity) == other)
end

local function nearestEnemy(bot: ServerPlayer): ServerPlayer?
    local nearest: ServerPlayer? = nil
    local nearestMeters = math.huge
    for _, other in Players.all() do
        local meters = vector.magnitude(other.position - bot.position)
        local isCloser = other ~= bot and other.isAlive and meters < nearestMeters
        if isCloser and isEnemy(bot, other) and canSee(bot, other) then
            nearest, nearestMeters = other, meters
        end
    end
    return nearest
end

Events.PlayerDamaged:connect(function(player, _amount, hit)
    local state = mine[player.matchId]
    local attacker: any = if hit then hit.attacker else nil
    if state and attacker and typeof(attacker) ~= "Character" and attacker ~= player then
        state.hurtBy = (attacker :: ServerPlayer).matchId
    end
end)

-- ============================================================
-- 4. Guns, fighting, and wandering
-- ============================================================

local function gunOf(bot: ServerPlayer): ServerWeapon?
    for _, weapon in bot.inventory do
        if weapon.slot == "primary" or weapon.slot == "secondary" then
            return weapon
        end
    end
    return nil
end

local function nearestGunLyingAround(bot: ServerPlayer): ServerEntity?
    local nearest: ServerEntity? = nil
    local nearestMeters = GUN_SEARCH_METERS
    for _, pickup in Entities.withTag(PICKUP_TAG) do
        local meters = vector.magnitude(pickup.position - bot.position)
        if type(pickup:getValue("traitor:weapon")) == "string" and meters < nearestMeters then
            nearest, nearestMeters = pickup, meters
        end
    end
    return nearest
end

local function wander(bot: ServerPlayer)
    if bot.isWalking then
        return
    end
    local angle = math.random() * 2 * math.pi
    local reach = WANDER_METERS * (0.4 + math.random() * 0.6)
    local away = vector.create(math.cos(angle), 0, math.sin(angle)) * reach
    local goal = Navigation.closestPoint(bot.position + away)
    if goal and vector.magnitude(goal - bot.position) > 1 and bot:walkTo(goal) then
        mine[bot.matchId].goal = goal
        bot.lookDirection = vector.create(goal.x - bot.position.x, 0, goal.z - bot.position.z)
    end
end

local function wasWalkingTo(bot: ServerPlayer, point: vector): boolean
    local goal = mine[bot.matchId].goal
    return goal ~= nil and vector.magnitude(goal - point) < GOAL_SLACK_METERS
end

-- Walks to the gun looking at it, and presses use once it's in reach,
-- like a player. Stopped short of it (stuck on something), it wanders a
-- little and comes at it again from there.
local function take(bot: ServerPlayer, pickup: ServerEntity)
    bot.lookDirection = pickup.position - bot.eyePosition
    if Use.targetOf(bot) == pickup then
        bot:stopWalking()
        bot.using = true
    elseif bot.isWalking then
        return
    elseif wasWalkingTo(bot, pickup.position) then
        wander(bot)
    elseif bot:walkTo(pickup.position) then
        mine[bot.matchId].goal = pickup.position
    end
end

-- Stops, turns to the target with a little spread, and pulls the
-- trigger every other look, so guns that fire once a press keep firing.
-- The gun comes out first: a trigger held on the crowbar swings it.
local function fight(bot: ServerPlayer, target: ServerPlayer, gun: ServerWeapon)
    local state = mine[bot.matchId]
    bot:stopWalking()
    state.goal = nil
    if not gun.isActive then
        bot.triggerDown = false
        bot:equip(gun)
    elseif gun.ammo == 0 then
        bot:reload()
    end
    local spread = vector.create(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
    bot.lookDirection = target.position + spread * (AIM_SPREAD_METERS * 2) - bot.eyePosition
    state.seenFor += 1
    bot.triggerDown = gun.isActive and state.seenFor >= REACTION_THINKS and not bot.triggerDown
end

local function think(bot: ServerPlayer)
    local state = mine[bot.matchId]
    bot.using = false
    if not bot.isAlive then
        bot.triggerDown = false
        state.seenFor = 0
        state.goal = nil
        return
    end
    local gun = gunOf(bot)
    local target = if gun then nearestEnemy(bot) else nil
    if gun and target then
        fight(bot, target, gun)
        return
    end
    state.seenFor = 0
    bot.triggerDown = false
    local pickup = if gun then nil else nearestGunLyingAround(bot)
    if pickup then
        take(bot, pickup)
    else
        wander(bot)
    end
end

Timers.every(THINK_SECONDS, function()
    for matchId in mine do
        local bot = Players.get(matchId)
        if bot then
            think(bot)
        end
    end
end)
