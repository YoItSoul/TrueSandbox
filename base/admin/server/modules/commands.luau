--!strict

-- ============================================================
-- Admin: typed commands
-- ============================================================
-- The same commands work in two places:
--   * the server window: type "kick bea griefing" and press Enter.
--     There's no player there, so every power is allowed.
--   * chat, starting with /: "/kick bea griefing". The rank of
--     whoever typed it decides. Base's chat mod never shows these
--     lines to anyone; it hands them to Console.runCommand.
--
-- Console.command registers each one with the engine, so "help" in
-- the server window and "/help" in chat list them all, and another
-- mod can't take a name that's already ours. To add a command, call
-- Console.command in a mod of your own; for one that works another
-- way, give yours a name of its own. Ranks in admin.toml decide who
-- may use each of ours. For a whole different admin mod, see
-- README.md: it gets its own id, and a game mode that leaves this
-- one out. Don't copy this one: a copy is a second set of commands.
--
-- The vote commands are only registered while [votes] in admin.toml
-- has a kind of vote on. With both off, the names votekick, votemap,
-- and vote are free for another mod's votes.
-- ============================================================

local PlayerCommands = require("./player_commands")
local RankEditor = require("./rank_editor")
local RoleActions = require("./role_actions")
local Ranks = require("./ranks")
local ServerCommands = require("./server_commands")
local Targets = require("./targets")
local Telling = require("./telling")
local VoteCommands = require("./vote_commands")

type Run = (caller: ServerPlayer?, words: { string }) -> string
type Command = { name: string, help: string, run: Run }

-- Made further down; admin_reload calls it.
local matchVoteCommands: () -> ()

local COMMANDS: { Command } = table.freeze({
    {
        name = "players",
        help = "players: everyone here, with their id and rank",
        run = ServerCommands.listPlayers,
    },
    {
        name = "admins",
        help = "admins [message]: who the admins are, or ask them for help",
        run = ServerCommands.admins,
    },
    {
        name = "report",
        help = "report <player> <what happened>: tells this server's admins (Report to True Sandbox on the scoreboard tells the safety team)",
        run = VoteCommands.report,
    },
    {
        name = "reports",
        help = "reports: the reports waiting for an admin",
        run = VoteCommands.reports,
    },
    {
        name = "kick",
        help = "kick <player> [reason]: removes them; they can join again",
        run = PlayerCommands.kick,
    },
    {
        name = "warn",
        help = "warn <player> <reason>: a warning they see and admins keep",
        run = PlayerCommands.warn,
    },
    {
        name = "warnings",
        help = "warnings <player>: everything they've been warned for",
        run = PlayerCommands.warnings,
    },
    {
        name = "unwarn",
        help = "unwarn <player>: takes back their newest warning",
        run = PlayerCommands.unwarn,
    },
    {
        name = "spectate",
        help = "spectate [player]: watch them unseen, or fly as a free camera with no name",
        run = PlayerCommands.spectate,
    },
    {
        name = "unspectate",
        help = "unspectate: stop spectating, back where you were",
        run = PlayerCommands.unspectate,
    },
    {
        name = "ban",
        help = "ban <player> <length> <reason> [note]: keeps them out (30m, 2h, 1d, 1w, forever)",
        run = PlayerCommands.ban,
    },
    {
        name = "unban",
        help = "unban <name or id>: lifts a ban",
        run = PlayerCommands.unban,
    },
    {
        name = "bans",
        help = "bans: lists the bans",
        run = PlayerCommands.listBans,
    },
    {
        name = "mute",
        help = "mute <player> [length] [chat or voice]: stops their chat and voice",
        run = PlayerCommands.mute,
    },
    {
        name = "unmute",
        help = "unmute <player>: lets them talk again",
        run = PlayerCommands.unmute,
    },
    {
        name = "bring",
        help = "bring <player>: puts them in front of you",
        run = PlayerCommands.bring,
    },
    {
        name = "goto",
        help = "goto <player>: takes you to them",
        run = PlayerCommands.goTo,
    },
    {
        name = "return",
        help = "return <player>: sends them back to before the last bring or goto",
        run = PlayerCommands.sendBack,
    },
    {
        name = "freeze",
        help = "freeze <player>: stops them moving or hurting anyone",
        run = PlayerCommands.freeze,
    },
    {
        name = "unfreeze",
        help = "unfreeze <player>: lets them move again",
        run = PlayerCommands.unfreeze,
    },
    {
        name = "cleanup",
        help = "cleanup <player>: removes everything they spawned",
        run = PlayerCommands.cleanup,
    },
    {
        name = "rank",
        help = "rank <player> <rank or player> [length]: gives them a rank, for good or a while (30d), or takes it away",
        run = PlayerCommands.rank,
    },
    {
        name = "ranks",
        help = "ranks: the ranks and what each can do",
        run = ServerCommands.listRanks,
    },
    {
        name = "role",
        help = "role <player> +<role> [length] or -<role>: gives or takes a role, like role bea +vip 30d; role <player> lists theirs",
        run = RoleActions.typed,
    },
    {
        name = "roles",
        help = "roles: the roles and what each gives",
        run = RoleActions.listTyped,
    },
    {
        name = "rankedit",
        help = "rankedit <rank> title, level, up, down, give, take, bans, or remove; rankedit new <name> [title]; rankedit undo: changes what a rank is",
        run = RankEditor.typed,
    },
    {
        name = "map",
        help = "map <map> [game mode]: plays that map next",
        run = ServerCommands.changeMap,
    },
    {
        name = "maps",
        help = "maps: the game modes and the maps each one fits",
        run = ServerCommands.listMaps,
    },
    {
        name = "restart",
        help = "restart: plays this match again from the start",
        run = ServerCommands.restart,
    },
    {
        name = "say",
        help = "say <message>: a message from you in everyone's chat",
        run = ServerCommands.say,
    },
    {
        name = "admin_reload",
        help = "admin_reload: reads admin.toml again now",
        run = function(caller: ServerPlayer?, words: { string }): string
            local said = ServerCommands.reload(caller, words)
            matchVoteCommands()
            return said
        end,
    },
} :: { Command })

local VOTE_COMMANDS: { Command } = table.freeze({
    {
        name = "votekick",
        help = "votekick <player> <reason>: starts a vote to kick them, when no admin is on",
        run = VoteCommands.voteKick,
    },
    {
        name = "votemap",
        help = "votemap <map> [game mode]: starts a vote to play that next, when no admin is on",
        run = VoteCommands.voteMap,
    },
    {
        name = "vote",
        help = "vote yes or vote no: your vote (F1 and F2 work too)",
        run = VoteCommands.vote,
    },
} :: { Command })

local voteConnections: { Connection } = {}

local function add(command: Command): Connection
    return Console.command(command.name, { help = command.help }, function(caller, text)
        Telling.tell(caller, command.run(caller, Targets.words(text)))
    end)
end

-- Registers the vote commands while a kind of vote is on, and frees
-- their names while none is. Called after admin.toml is read.
function matchVoteCommands()
    local rules = Ranks.voteRules()
    local isWanted = rules.kick or rules.map
    if isWanted and #voteConnections == 0 then
        for _, command in VOTE_COMMANDS do
            table.insert(voteConnections, add(command))
        end
    elseif not isWanted and #voteConnections > 0 then
        for _, connection in voteConnections do
            connection:disconnect()
        end
        table.clear(voteConnections)
    end
end

local function register()
    for _, command in COMMANDS do
        add(command)
    end
    matchVoteCommands()
end

return table.freeze({ register = register, matchVoteCommands = matchVoteCommands })
