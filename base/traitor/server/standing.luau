--!strict

-- ============================================================
-- Traitor: standing
-- ============================================================
-- Everyone starts with a standing of 100. Hurting your own side lowers
-- it (a quarter of the damage, and 15 more for a kill); each round you
-- play raises it by 5 again, up to 100. It keeps random killing in
-- check without kicking anyone, and everyone can see it on the
-- scoreboard.
--
-- The standing a round starts with is the one in effect all round,
-- like TTT's karma: it sets how hard you hit, from full damage at 90
-- and up down to half at 0, and it's the number on the scoreboard.
-- What you gain or lose during a round counts from the next one on.
-- Only you see that next number before the round ends (a tag on your
-- own row): a number that dropped mid-round for everyone to see would
-- give away who just hurt their own side.
--
-- It lasts the session, and leaving doesn't reset it: it's kept by
-- serverId (matchId for players with no account, like bots), so
-- someone who comes back, even mid-round, has what they left with.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")
-- penaltyPerDamage, killPenalty, roundRecovery, fullDamageFrom, and
-- leastDamageShare, changed with "traitor:setup".
local settings = require("./modules/settings").values

local EVERYONE: ValueOptions = { visibleTo = "everyone" }
local OWNER: ValueOptions = { visibleTo = "owner" }
local FULL = 100

-- Each player's standing as it is now, by who they are on this server.
local standing: { [string]: number } = {}
-- That key for each matchId, kept after they leave.
local keys: { [string]: string } = {}
-- How hard each player hits this round, from the standing it started with.
local damageShare: { [string]: number } = {}
local isPlaying = false

local function keyOf(matchId: string): string
    return keys[matchId] or matchId
end

local function standingOf(matchId: string): number
    return standing[keyOf(matchId)] or FULL
end

local function rounded(value: number): number
    return math.floor(value + 0.5)
end

-- The standing in effect, for everyone, and the one that counts from
-- the next round, for the player alone.
local function show(matchId: string)
    local player = Players.get(matchId)
    if player then
        player:setValue("traitor:standing", rounded(standingOf(matchId)), EVERYONE)
        player:setValue("traitor:next_standing", rounded(standingOf(matchId)), OWNER)
    end
end

local function showNext(matchId: string)
    local player = Players.get(matchId)
    if player then
        player:setValue("traitor:next_standing", rounded(standingOf(matchId)), OWNER)
    end
end

local function setStanding(matchId: string, value: number)
    standing[keyOf(matchId)] = math.clamp(value, 0, FULL)
    if isPlaying then
        showNext(matchId)
    else
        show(matchId)
    end
end

local function shareFor(matchId: string): number
    local value = standingOf(matchId)
    if value >= settings.fullDamageFrom then
        return 1
    end
    local least = settings.leastDamageShare
    return least + (1 - least) * value / settings.fullDamageFrom
end

-- A server can set a standing below which a player is kicked when a
-- round ends (kickBelow, 0 by default, which never kicks). Bots and
-- whoever hosts the game are never kicked. Coming back doesn't reset
-- standing, so someone kicked comes back with what they left with.
local function kickTheWorst()
    local limit = settings.kickBelow
    if limit <= 0 then
        return
    end
    for _, player in Players.all() do
        local value = rounded(standingOf(player.matchId))
        if value < limit and not player.isBot and not player.isHost then
            Messages.post("chat:say", { text = `{player.name} was kicked for hurting their own side (standing {value}).` })
            player:kick(`You hurt your own side too often: your standing fell to {value}, and this server kicks below {limit}.`)
        end
    end
end

-- Someone joining mid-round has what they left with, in effect until
-- the round is over.
Events.PlayerJoined:connect(function(player)
    keys[player.matchId] = player.serverId or player.matchId
    if isPlaying then
        damageShare[player.matchId] = shareFor(player.matchId)
    end
    show(player.matchId)
end)

Messages.listen("traitor:phase", function(data: any)
    isPlaying = data.phase == Shared.PLAYING
    if data.phase == Shared.PLAYING then
        damageShare = {}
        for _, matchId in data.players do
            damageShare[matchId] = shareFor(matchId)
            show(matchId)
        end
    elseif data.phase == Shared.OVER then
        for matchId in Roles.all() do
            setStanding(matchId, standingOf(matchId) + settings.roundRecovery)
        end
        -- Catch up everyone whose standing changed this round, role or not.
        for _, player in Players.all() do
            show(player.matchId)
        end
        kickTheWorst()
    end
end)

local function attackerOf(hit: PlayerHit): ServerPlayer?
    local attacker: any = hit.attacker
    if not attacker or typeof(attacker) == "Character" then
        return nil
    end
    return attacker
end

local function sameSide(first: string, second: string): boolean
    local firstSide, secondSide = Roles.sideOf(Roles.of(first)), Roles.sideOf(Roles.of(second))
    return firstSide ~= nil and firstSide == secondSide
end

-- Low standing, softer hits, by the standing the round started with.
Events.PlayerHit:connect(function(hit)
    local attacker = attackerOf(hit)
    if isPlaying and attacker then
        hit.damage *= damageShare[attacker.matchId] or 1
    end
end)

Events.PlayerDamaged:connect(function(player, amount, hit)
    local attacker = if hit then attackerOf(hit) else nil
    if isPlaying and attacker and attacker.matchId ~= player.matchId and sameSide(attacker.matchId, player.matchId) then
        -- A hit can be bigger than the health it took; count only what it could.
        local taken = math.min(amount, player.maxHealth)
        setStanding(attacker.matchId, standingOf(attacker.matchId) - taken * settings.penaltyPerDamage)
    end
end)

Events.PlayerDied:connect(function(player, hit)
    local attacker = if hit then attackerOf(hit) else nil
    if isPlaying and attacker and attacker.matchId ~= player.matchId and sameSide(attacker.matchId, player.matchId) then
        setStanding(attacker.matchId, standingOf(attacker.matchId) - settings.killPenalty)
    end
end)
