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
--   modules/role_file.luau      roles in admin.toml ([roles.vip])
--   modules/held_roles.luau     keeping roles across joins and
--                               restarts, and saying when one ends
--   modules/role_actions.luau   giving and taking roles (/role)
--   modules/admin_log.luau      the admin log, and through
--                               modules/public_log.luau the one
--                               every player can read
--   modules/duty.luau           on duty and off duty
--   modules/staff_powers.luau   noclip, god, and slay, which
--                               everyone sees
--   modules/silence.luau        silent actions, still logged
--   modules/accountability_file.luau
--                               [accountability] in admin.toml
--   modules/telling.luau        telling players, and showing ranks
--   modules/targets.luau        who a typed name means
--
-- Nothing here trusts a player's game. The game asks; the server
-- checks the asker's rank and the target's, every time.
-- ============================================================

local Actions = require("./modules/actions")
local AdminLog = require("./modules/admin_log")
local Commands = require("./modules/commands")
local Duty = require("./modules/duty")
local DutyState = require("./modules/duty_state")
local LogRequests = require("./modules/log_requests")
local HeldRoles = require("./modules/held_roles")
local MenuRequests = require("./modules/menu_requests")
local Moving = require("./modules/moving")
local PermissionAnswers = require("./modules/permission_answers")
local PublicLog = require("./modules/public_log")
local Ranks = require("./modules/ranks")
local Reports = require("./modules/reports")
local Spectating = require("./modules/spectating")
local Targets = require("./modules/targets")
local Telling = require("./modules/telling")
local Told = require("../shared/told")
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
HeldRoles.listen()
LogRequests.listen()
DutyState.listenToRounds()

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
    HeldRoles.restore(player)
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
    -- The owner hears how much staff did while they were away.
    local away = PublicLog.whileAway(player)
    if away then
        Telling.tellLine(player, away)
    end
end

Events.PlayerJoined:connect(welcome)
for _, player in Players.all() do
    Telling.showRank(player)
    HeldRoles.restore(player)
    Actions.restoreMute(player)
end

-- ============================================================
-- Ranks given for a while
-- ============================================================
-- "rank bea moderator 30d" ends on the server's clock. Every few
-- seconds, ranks whose time is up are taken away, and anyone here
-- who had one is told and shown their rank again. Roles end the
-- same way, in the engine (modules/held_roles.luau says so).

local RANK_CHECK_SECONDS = 5

Timers.every(RANK_CHECK_SECONDS, function()
    for _, ended in Ranks.sweep() do
        AdminLog.record(`{ended.accountId}'s rank {ended.rank} ended on time`)
        for _, player in Players.all() do
            if player.accountId == ended.accountId then
                Telling.tell(player, Told.make("Your {rank} rank has ended.", { rank = ended.rank }))
                Telling.showRank(player)
            end
        end
    end
end)

Events.PlayerLeft:connect(function(player)
    Targets.remember(player)
    Moving.forget(player)
    Spectating.forget(player)
    Duty.forget(player)
    Reports.forget(player)
    PublicLog.noteSeen(player)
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
