--!strict

-- ============================================================
-- Admin: the server's side
-- ============================================================
-- This file only wires the parts together. The parts:
--
--   modules/ranks.luau          admin.toml, ranks, and who has which
--   modules/permission_answers.luau
--                               deciding every mod's permissions
--   modules/actions.luau        kick, ban, unban, mute
--   modules/moving.luau         bring, goto, return, freeze, clean up
--   modules/server_actions.luau map, restart, say, giving ranks
--   modules/commands.luau       the typed commands (server window and /chat)
--   modules/menu_requests.luau  answering the admin menu
--   modules/spectating.luau     watching players unseen
--   modules/warnings.luau       warnings players see and admins keep
--   modules/votes.luau          vote kick and vote map, with
--                               vote_rules.luau and vote_outcomes.luau
--   modules/reports.luau        reports from players to admins, and
--                               appeals from banned players
--   modules/rank_editor.luau    changing ranks in the game, saved to
--                               ranks.toml by modules/rank_edits.luau
--   modules/admin_log.luau      the admin log
--   modules/telling.luau        telling players, and showing ranks
--   modules/targets.luau        who a typed name means
--
-- Nothing here trusts a player's game. The game asks; the server
-- checks the asker's rank and the target's, every time.
-- ============================================================

local Actions = require("./modules/actions")
local Commands = require("./modules/commands")
local MenuRequests = require("./modules/menu_requests")
local Moving = require("./modules/moving")
local PermissionAnswers = require("./modules/permission_answers")
local Ranks = require("./modules/ranks")
local Reports = require("./modules/reports")
local Spectating = require("./modules/spectating")
local Targets = require("./modules/targets")
local Telling = require("./modules/telling")
local VoteRules = require("./modules/vote_rules")
local Votes = require("./modules/votes")
local Warnings = require("./modules/warnings")

-- Read admin.toml (made from the template the first time), make
-- this mod's powers permissions, and decide everyone's unless
-- admin.toml leaves that to another mod.
Ranks.reload()
PermissionAnswers.defineOwnPowers()
PermissionAnswers.follow(Ranks.decidesPermissions())

Commands.register()
Targets.listen()
MenuRequests.listen()
Spectating.listen()
Warnings.listen()
Reports.listen()
VoteRules.listen()
Votes.listen()

-- ============================================================
-- Joining and leaving
-- ============================================================
-- admin.toml is read again whenever someone joins, so a host can
-- add a friend to it and have it work the moment they join. When
-- many join in the same moment (everyone, after a map change), it's
-- read once for all of them. Only a change in what it says shows
-- everyone's rank again; otherwise just the one joining is told
-- theirs. With 500 players, telling everyone for every join would
-- be 250,000 ranks sent as the server fills.

local readAt = -1

-- Reads the ranks again, once a moment. Gives back whether anyone's
-- rank may have changed.
local function readRanksAgain(): boolean
    if Timers.now() == readAt then
        return false
    end
    readAt = Timers.now()
    local before = Ranks.fingerprint()
    Ranks.reload()
    PermissionAnswers.follow(Ranks.decidesPermissions())
    Commands.matchVoteCommands()
    return Ranks.fingerprint() ~= before
end

local function welcome(player: ServerPlayer)
    if readRanksAgain() then
        for _, everyone in Players.all() do
            Telling.showRank(everyone)
        end
    else
        Telling.showRank(player)
    end
    Actions.restoreMute(player)
    local message = Ranks.welcome()
    if message ~= "" then
        Messages.post("chat:tell", { matchId = player.matchId, text = message })
    end
    -- A warning given while they were away, reports waiting for an
    -- admin, and a vote already running.
    Warnings.showUnseen(player)
    Reports.remind(player)
    Votes.showRunning()
end

Events.PlayerJoined:connect(welcome)
for _, player in Players.all() do
    Telling.showRank(player)
    Actions.restoreMute(player)
end

Events.PlayerLeft:connect(function(player)
    Targets.remember(player)
    Moving.forget(player)
    Spectating.forget(player)
end)

-- ============================================================
-- Keeping frozen players frozen and harmless
-- ============================================================

-- A game mode may set speeds when someone respawns, in its own
-- PlayerSpawned handler, which can run after this one. So the
-- freeze goes back on a moment later.
local REFREEZE_SECONDS = 0.1

Events.PlayerSpawned:connect(function(player)
    Timers.after(REFREEZE_SECONDS, function()
        if player:isValid() then
            Moving.keepFrozen(player)
        end
    end)
end)

Events.PlayerHit:connect(function(hit)
    local attacker: any = hit.attacker
    local shooter: ServerPlayer? = if attacker and typeof(attacker) ~= "Character" then attacker else nil
    if shooter and Moving.isFrozen(shooter) then
        hit.damage = 0
    end
end)

-- What players spawn, so "cleanup" knows what's theirs.
Events.EntitySpawned:connect(Moving.noteOwned)

-- A banned player sent an appeal from their ban screen. It waits on
-- the menu's Reports page next to what the ban was.
Events.BanAppealed:connect(Reports.appeal)
