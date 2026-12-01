--!strict

-- ============================================================
-- Admin: commands for everyone (votes and reports)
-- ============================================================
-- Unlike the rest, these are for every player, ranked or not:
--
--   votekick <player> <reason>   starts a vote to kick them
--   votemap <map> [game mode]    starts a vote to play that next
--   vote yes / vote no           votes; "vote" alone says what's on
--   vote cancel                  stops it (admins with kick)
--   report <player> <what>       tells this server's admins
--   reports                      the ones waiting (admins)
-- ============================================================

local CommandWords = require("./command_words")
local Reports = require("./reports")
local Shared = require("../../shared/admin")
local Targets = require("./targets")
local Telling = require("./telling")
local Told = require("../../shared/told")
local Votes = require("./votes")

local KICK_HELP = Told.make("Type votekick <player> <reason>. Reasons: cheating, harassment, griefing, hate, other.")

local function voteKick(caller: ServerPlayer?, words: { string }): Telling.Said
    local reason = Shared.REASON_WORDS[string.lower(words[2] or "")]
    if not words[1] or not reason then
        return KICK_HELP
    end
    return CommandWords.onOne(caller, words, function(player)
        return Votes.startKick(caller, player, reason)
    end)
end

-- votemap <map> [game mode]: without a game mode, keeps the one
-- playing. The map must be one that game mode can play on.
local function voteMap(caller: ServerPlayer?, words: { string }): Telling.Said
    local current = Session.current()
    local gameMode = words[2] or (if current then current.gameMode.id else "")
    local wanted = string.lower(words[1] or "")
    if wanted == "" then
        return Told.make("Type votemap <map> [game mode]. Type maps to see them.")
    end
    for _, map in Session.maps(gameMode) do
        if string.lower(map.id) == wanted or string.lower(map.name) == wanted then
            return Votes.startMap(caller, gameMode, map.id, map.name)
        end
    end
    return Told.make('There\'s no map "{map}" for {gameMode}. Type maps to see them.', { map = words[1], gameMode = gameMode })
end

local function vote(caller: ServerPlayer?, words: { string }): Telling.Said
    local choice = string.lower(words[1] or "")
    if choice == "cancel" then
        return Votes.cancel(caller)
    elseif not caller then
        return Told.make("Votes are for players.")
    elseif choice == "" then
        Votes.showRunning()
        return Told.make("Type vote yes or vote no, or press the keys on the vote card.")
    end
    return Votes.cast(caller, choice)
end

-- report <player> <what happened>. A name that fits nobody is kept
-- as part of the message, so "report the guy in red is spawnkilling"
-- still gets through.
local function report(caller: ServerPlayer?, words: { string }): Telling.Said
    local found = Targets.find(words[1] or "", caller, false)
    if found.problem then
        return Reports.report(caller, nil, CommandWords.rest(words, 1))
    end
    return Reports.report(caller, found.players[1], CommandWords.rest(words, 2))
end

local function reports(caller: ServerPlayer?, _words: { string }): Telling.Said
    return Reports.listWaiting(caller)
end

return table.freeze({
    voteKick = voteKick,
    voteMap = voteMap,
    vote = vote,
    report = report,
    reports = reports,
})
