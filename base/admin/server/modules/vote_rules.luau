--!strict

-- ============================================================
-- Admin: who may start a vote, who may vote, and how many it takes
-- ============================================================
-- Votes are for servers with nobody to ask. They're how a group of
-- strangers gets rid of a griefer, and also how a group gets rid of
-- someone it just doesn't like, so every rule here is about the
-- second case. What went wrong elsewhere, and the guard for it:
--
--   A crowd joins to vote someone out (TF2's bot hosts did this).
--     Only players here for voter_minutes can vote or start one.
--   A few friends kick the one stranger. A kick needs kick_share
--     of everyone who could vote, not of those who did, and at
--     least 3 yes votes, on a server of min_players or more.
--   The same person voted on again and again. After a vote against
--     someone fails, nobody can start one against them for
--     cooldown_minutes, and whoever started a vote waits as long
--     before starting another.
--   Kicking the admins. Nobody with a rank, and never the host,
--     can be voted out; and while an admin is on, votes wait for
--     them (only_without_admins), since they can just ask.
--   Leaving to dodge it. The vote goes on; if it passes, they're
--     kept out by account anyway.
--   Picking on whoever voted yes. Votes are secret: players only
--     see the totals. The admin log keeps the names.
-- ============================================================

local Ranks = require("./ranks")
local Telling = require("./telling")
local Told = require("../../shared/told")

local FEWEST_KICK_YES = 3
local FEWEST_MAP_YES = 2
local JOINED_KEY = "joined"
local MINUTE = 60
-- Everyone leaves and joins again on a map change, so coming back
-- this soon keeps the time they first joined.
local BACK_SOON_SECONDS = 120
local SAVE_SECONDS = 5

type Visit = { joined: number, left: number? }

-- When each account joined, kept with Storage, since a map change
-- starts the mods again. Someone who left longer ago than
-- BACK_SOON_SECONDS starts again anyway, so they're let go, and the
-- list is only ever about as long as the server is full. With
-- hundreds joining at once after a map change, it's saved once
-- every SAVE_SECONDS rather than once for each of them.
local visits: { [string]: Visit } = {}
local isSaveWaiting = false

local function readVisits()
    for account, visit in Storage.get(JOINED_KEY, {} :: { [any]: any }) do
        if type(account) == "string" and type(visit) == "table" and type(visit.joined) == "number" then
            visits[account] = { joined = visit.joined, left = if type(visit.left) == "number" then visit.left else nil }
        end
    end
end

local function saveVisits()
    isSaveWaiting = false
    local now = os.time()
    local saved: { [string]: JsonValue } = {}
    for account, visit in visits do
        local left = visit.left
        if left and now - left > BACK_SOON_SECONDS then
            visits[account] = nil
        else
            saved[account] = { joined = visit.joined, left = left }
        end
    end
    Storage.set(JOINED_KEY, saved)
end

local function saveSoon()
    if not isSaveWaiting then
        isSaveWaiting = true
        Timers.after(SAVE_SECONDS, saveVisits)
    end
end

-- Players are known by account. (Test players made by the
-- engine have none, so their matchId stands in.)
local function keyOf(player: ServerPlayer): string
    return player.accountId or player.matchId
end

local function noteJoined(player: ServerPlayer)
    local account = keyOf(player)
    local visit = visits[account]
    local isBackSoon = visit and (not visit.left or os.time() - visit.left <= BACK_SOON_SECONDS)
    visits[account] = { joined = if visit and isBackSoon then visit.joined else os.time(), left = nil }
    saveSoon()
end

local function noteLeft(player: ServerPlayer)
    local visit = visits[keyOf(player)]
    if visit then
        visit.left = os.time()
        saveSoon()
    end
end

local function hasBeenHereLongEnough(player: ServerPlayer): boolean
    local visit = visits[keyOf(player)]
    return visit ~= nil and os.time() - visit.joined >= Ranks.voteRules().voterMinutes * MINUTE
end

-- Everyone who can vote now: here long enough, and not the one a
-- kick vote is about (by matchId, since they may have left).
local function voters(aboutMatchId: string): { ServerPlayer }
    local list: { ServerPlayer } = {}
    for _, player in Players.all() do
        if player.matchId ~= aboutMatchId and hasBeenHereLongEnough(player) then
            table.insert(list, player)
        end
    end
    return list
end

local function needed(kind: string, voterCount: number): number
    local rules = Ranks.voteRules()
    local share = if kind == "kick" then rules.kickShare else rules.mapShare
    local fewest = if kind == "kick" then FEWEST_KICK_YES else FEWEST_MAP_YES
    return math.max(fewest, math.ceil(share * voterCount - 1e-9))
end

-- The admin on now, if votes should wait for them.
local function adminOn(): ServerPlayer?
    if not Ranks.voteRules().onlyWithoutAdmins then
        return nil
    end
    for _, player in Players.all() do
        if Telling.isStaff(player) then
            return player
        end
    end
    return nil
end

-- Why this player can't start a vote right now, or nil.
local function startProblem(starter: ServerPlayer, kind: string, lastStarted: number?): Told.Told?
    local rules = Ranks.voteRules()
    local isOn = if kind == "kick" then rules.kick else rules.map
    local admin = adminOn()
    if not isOn then
        return Told.make(if kind == "kick" then "Vote kicks are off on this server." else "Vote maps are off on this server.")
    elseif admin then
        return Told.make("{name} is an admin and is on now: ask them with /report or /admins.", { name = admin.name })
    elseif not hasBeenHereLongEnough(starter) then
        return Told.make("You can start a vote once you've been here {minutes} minutes.", { minutes = rules.voterMinutes })
    elseif lastStarted and os.time() - lastStarted < rules.cooldownMinutes * MINUTE then
        return Told.make("You started a vote a moment ago. Try again in a few minutes.")
    end
    return nil
end

-- The mods start again with each match, so this is when it began.
local matchStartedAt = os.time()

local function matchTooYoung(minutes: number): Told.Told?
    if os.time() - matchStartedAt < minutes * MINUTE then
        return Told.make("Map votes open {minutes} minutes into a match.", { minutes = minutes })
    end
    return nil
end

-- Why this player can't be voted out, or nil.
local function targetProblem(starter: ServerPlayer, target: ServerPlayer, failedAt: number?): Told.Told?
    local rules = Ranks.voteRules()
    if target == starter then
        return Told.make("You can't start a vote to kick yourself.")
    elseif target.isHost or Ranks.rankOf(target) then
        return Told.make("{name} has a rank, so they can't be voted out.", { name = target.name })
    elseif Players.count() < rules.fewestPlayers then
        return Told.make("A vote kick needs at least {players} players here.", { players = rules.fewestPlayers })
    elseif failedAt and os.time() - failedAt < rules.cooldownMinutes * MINUTE then
        return Told.make("A vote to kick {name} failed a moment ago. Try again in a few minutes.", { name = target.name })
    end
    return nil
end

local function listen()
    readVisits()
    Events.PlayerJoined:connect(noteJoined)
    Events.PlayerLeft:connect(noteLeft)
    for _, player in Players.all() do
        noteJoined(player)
    end
end

return table.freeze({
    voters = voters,
    needed = needed,
    startProblem = startProblem,
    targetProblem = targetProblem,
    hasBeenHereLongEnough = hasBeenHereLongEnough,
    keyOf = keyOf,
    matchTooYoung = matchTooYoung,
    listen = listen,
})
