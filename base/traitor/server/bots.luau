--!strict

-- ============================================================
-- Traitor: bots
-- ============================================================
-- Off unless the host picks "Fill the game with bots" when the game
-- starts (the main menu's Who can play, read with Session.bots() in
-- modules/settings.luau), or a server or a mod turns it on:
--
--   Messages.post("traitor:setup", { fillWithBots = true, fillTo = 8, botSkill = "normal" })
--
-- Then bots fill the game up to fillTo players (the host's pick, 8 to
-- start with, and never fewer than leastPlayers), as many as the
-- server takes (max_bots in server.toml). When someone joins, one bot
-- leaves to make room. To the rest of the mode a bot is an ordinary
-- player: it's dealt a role, dies, and comes back like anyone
-- (Players.addBot).
--
-- They play like a person with common sense, and they play fair: a
-- bot knows only what a person in its place could know. What it sees
-- (in front of it, with nothing in the way), hears, and is told in
-- chat, and what its own role says. It never reads anyone's role, and
-- its aim has a person's reaction time and misses.
--
--   modules/bot_round.luau      what the round lets a bot know
--   modules/bot_mind.luau       what each bot knows
--   modules/bot_senses.luau     seeing, on a budget of rays
--   modules/bot_hearing.luau    hearing, and feeling a hit
--   modules/bot_evidence.luau   who to trust
--   modules/bot_chat.luau       talking and reading the chat
--   modules/bot_aim.luau        aiming and shooting
--   modules/bot_moves.luau      walking, cover, doors, and harm
--   modules/bot_gear.luau       guns, ammo, and gear
--   modules/bot_fight.luau      a fight
--   modules/bot_crew.luau       playing the crew
--   modules/bot_inspector.luau  the inspector's tools
--   modules/bot_traitor.luau    playing a traitor
--   modules/bot_witnesses.luau  who could see a traitor strike
--   modules/bot_traitor_gear.luau  a traitor's gear
--   modules/bot_traitor_talk.luau  a traitor's talk and teamwork
--   modules/bot_skill.luau      easy, normal, and hard
--
-- Every bot thinks a few times a second on the game's clock, never
-- each frame, and spreads out from the others, so 20 bots stay cheap.
-- ============================================================

local Shared = require("../shared/traitor")
local BotChat = require("./modules/bot_chat")
local BotCrew = require("./modules/bot_crew")
local BotEvidence = require("./modules/bot_evidence")
local BotFight = require("./modules/bot_fight")
local BotHearing = require("./modules/bot_hearing")
local BotMind = require("./modules/bot_mind")
local BotMoves = require("./modules/bot_moves")
local BotRound = require("./modules/bot_round")
local BotSenses = require("./modules/bot_senses")
local BotSkill = require("./modules/bot_skill")
local BotTraitor = require("./modules/bot_traitor")
local Settings = require("./modules/settings")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- fillWithBots, fillTo, and leastPlayers, changed with "traitor:setup".
local settings = Settings.values

-- How often the bots that are due to think get to, in seconds.
local SLICE_SECONDS = 0.05
local DEAD_THINK_SECONDS = 0.5
local MAKE_ROOM = "Someone joined, so this bot made room"

-- ============================================================
-- 1. Filling the game
-- ============================================================

local function botsOnServer(): number
    local count = 0
    for _, player in Players.all() do
        if player.isBot then
            count += 1
        end
    end
    return count
end

-- A bot to send away: mid-round only one that's dead, so a bot leaving
-- never decides the round (leaving counts as dying); the rest go when
-- the round is over, and whoever joined watches until then anyway.
local function botToSendAway(): string?
    local isMidRound = BotRound.isPlaying()
    for matchId in BotMind.all() do
        local bot = Players.get(matchId)
        if not isMidRound or (bot ~= nil and not bot.isAlive) then
            return matchId
        end
    end
    return nil
end

local function sendOneAway()
    local matchId = botToSendAway()
    if matchId == nil then
        return
    end
    BotMind.remove(matchId)
    local bot = Players.get(matchId)
    if bot then
        bot:kick(MAKE_ROOM)
    end
end

-- Enough bots to reach fillTo players (or leastPlayers, if that's
-- more), never more than the server takes. Bots other mods add are
-- left alone.
local function fill()
    local own = BotMind.count()
    local others = Players.count() - own
    local target = math.max(settings.fillTo, settings.leastPlayers)
    local wanted = if settings.fillWithBots then math.max(target - others, 0) else 0
    local room = Players.maxBots() - botsOnServer()
    for _ = 1, math.min(wanted - own, room) do
        local mind = BotMind.add(Players.addBot().matchId)
        mind.nextThinkAt = Timers.now() + math.random() * 0.3
    end
    for _ = 1, own - wanted do
        sendOneAway()
    end
end

-- A moment later, so whoever is leaving is gone from Players.all().
local function fillSoon()
    Timers.after(0, fill)
end

-- Bots that waited for the round to be over go now.
Messages.listen("traitor:phase", function(data: any)
    if data.phase ~= Shared.PLAYING then
        fillSoon()
    end
end)

Settings.watch(function(names)
    local isFilling = table.find(names, "fillWithBots") or table.find(names, "fillTo")
    if isFilling or table.find(names, "leastPlayers") then
        fill()
    end
end)

Events.PlayerJoined:connect(function(player)
    if not player.isBot then
        fillSoon()
    end
end)

Events.PlayerLeft:connect(function(player)
    BotMind.remove(player.matchId)
    fillSoon()
end)

-- ============================================================
-- 2. A new round, and what's said in chat
-- ============================================================

Messages.listen("traitor:phase", function(data: any)
    if data.phase == Shared.PREPARING or data.phase == Shared.WARM_UP then
        for _, mind in BotMind.all() do
            BotMind.forget(mind)
        end
    end
end)

BotChat.onClaim(function(mind, speaker, claim)
    BotEvidence.heard(mind, speaker, claim)
    if BotRound.isPlaying() and BotRound.isTraitor(mind.matchId) then
        BotTraitor.heard(mind, speaker, claim)
    end
end)

-- ============================================================
-- 3. Thinking
-- ============================================================

-- Everyone alive and in the game, gathered once for every bot that
-- thinks in this slice.
local people: { ServerPlayer } = {}

local function gatherPeople()
    table.clear(people)
    for _, player in Players.all() do
        if player.isAlive and not player.isSpectating then
            table.insert(people, player)
        end
    end
end

-- While warming up it's a free for all: anyone it sees is fair game.
local function warmUp(mind: Mind, bot: ServerPlayer, moment: Moment)
    local anyone = BotFight.closestSeen(mind, bot, moment, function()
        return true
    end)
    if not anyone or not BotFight.fight(mind, bot, anyone, moment) then
        BotCrew.getReady(mind, bot, moment)
    end
end

local function act(mind: Mind, bot: ServerPlayer, moment: Moment)
    if BotRound.isWarmingUp() then
        warmUp(mind, bot, moment)
    elseif not BotRound.isPlaying() then
        BotCrew.getReady(mind, bot, moment)
    elseif BotRound.isTraitor(bot.matchId) then
        BotTraitor.think(mind, bot, moment)
    else
        BotCrew.think(mind, bot, moment)
    end
end

local function think(mind: Mind, bot: ServerPlayer, now: number)
    bot.using = false
    if not bot.isAlive or bot.isSpectating then
        BotFight.calmDown(mind, bot)
        mind.nextThinkAt = now + DEAD_THINK_SECONDS
        return
    end
    local skill = BotSkill.current()
    local moment: Moment = { now = now, seconds = math.clamp(now - mind.lastThinkAt, SLICE_SECONDS, 1), people = people }
    mind.lastThinkAt = now
    BotSenses.look(mind, bot, people, now)
    BotHearing.listen(mind, bot, now)
    BotEvidence.fade(mind, moment.seconds)
    act(mind, bot, moment)
    BotMoves.keepUp(mind, bot, now)
    local interval = if mind.target then skill.fightThinkSeconds else skill.thinkSeconds
    mind.nextThinkAt = now + interval * (0.85 + math.random() * 0.3)
end

Timers.every(SLICE_SECONDS, function()
    BotSenses.refill(SLICE_SECONDS)
    local now = Timers.now()
    local isGathered = false
    for matchId, mind in BotMind.all() do
        local bot = if now >= mind.nextThinkAt then Players.get(matchId) else nil
        if not bot then
            continue
        end
        if not isGathered then
            gatherPeople()
            isGathered = true
        end
        think(mind, bot, now)
    end
end)
