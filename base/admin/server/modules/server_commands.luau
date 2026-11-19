--!strict

-- ============================================================
-- Admin: commands about the server
-- ============================================================
-- Lists (players, admins, ranks, maps) and server-wide changes
-- (map, restart, say, admin_reload). "admins" is for everyone: it's
-- how a player finds out who the admins are, and with a message it
-- reaches every admin on the server at once.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local CommandWords = require("./command_words")
local PermissionAnswers = require("./permission_answers")
local Ranks = require("./ranks")
local ServerActions = require("./server_actions")
local Shared = require("../../shared/admin")
local Telling = require("./telling")

local function listPlayers(caller: ServerPlayer?, _words: { string }): string
    if caller and not Telling.isStaff(caller) then
        return "Only admins see everyone's ids. Type /admins to see who the admins are."
    end
    local lines = {}
    for _, player in Players.all() do
        local rank = Ranks.rankOf(player)
        local title = if rank then rank.title else "Player"
        local source = Ranks.sourceOf(player)
        local from = if source ~= "" then ` ({source})` else ""
        table.insert(lines, `{player.name}  {player.accountId or "(no id)"}  {title}{from}`)
    end
    if #lines == 0 then
        return "Nobody is on the server."
    end
    return table.concat(lines, if caller then "; " else "\n")
end

local function tellAdmins(caller: ServerPlayer?, message: string): string
    local line = `To admins from {Actions.byName(caller)}: {message}`
    Log.info(line)
    local reached = 0
    for _, player in Players.all() do
        if Telling.isStaff(player) and player ~= caller then
            Messages.post("chat:tell", { matchId = player.matchId, text = line })
            reached += 1
        end
    end
    AdminLog.record(`{AdminLog.who(caller)} wrote to the admins: {message}`)
    if reached == 0 then
        return "No admins are on right now. Your message is in the server's log."
    end
    return "Sent to the admins."
end

local function admins(caller: ServerPlayer?, words: { string }): string
    local message = CommandWords.rest(words, 1)
    if message ~= "" then
        return tellAdmins(caller, message)
    end
    local online = {}
    for _, player in Players.all() do
        local rank = Ranks.rankOf(player)
        if rank then
            table.insert(online, `{player.name} ({rank.title})`)
        end
    end
    if #online == 0 then
        return "No admins are on right now."
    end
    return `Admins on now: {table.concat(online, ", ")}. Type /admins <message> to ask them for help.`
end

local function listRanks(_caller: ServerPlayer?, _words: { string }): string
    local lines = {}
    for _, rank in Ranks.sorted() do
        local powers = {}
        for _, power in Shared.POWERS do
            if rank.powers[power] then
                table.insert(powers, power)
            end
        end
        table.insert(lines, `{rank.name} (level {rank.level}): {table.concat(powers, ", ")}`)
    end
    return table.concat(lines, "; ")
end

local function listMaps(_caller: ServerPlayer?, _words: { string }): string
    local lines = {}
    for _, gameMode in Session.gameModes() do
        table.insert(lines, `{gameMode.id}: {table.concat(gameMode.maps, ", ")}`)
    end
    return table.concat(lines, "; ")
end

-- map <map> [game mode]: without a game mode, keeps the one playing.
local function changeMap(caller: ServerPlayer?, words: { string }): string
    local current = Session.current()
    local gameMode = words[2] or (if current then current.gameMode.id else "")
    if not words[1] then
        return "Type map <map> [game mode]. Type maps to see them."
    end
    return ServerActions.changeMap(caller, gameMode, words[1])
end

local function restart(caller: ServerPlayer?, _words: { string }): string
    return ServerActions.restart(caller)
end

local function say(caller: ServerPlayer?, words: { string }): string
    return ServerActions.say(caller, CommandWords.rest(words, 1))
end

local function reload(caller: ServerPlayer?, _words: { string }): string
    if not Ranks.has(caller, "ranks") then
        return "Your rank can't reload admin.toml."
    end
    local problems = Ranks.reload()
    PermissionAnswers.follow(Ranks.decidesPermissions())
    for _, player in Players.all() do
        Telling.showRank(player)
    end
    AdminLog.record(`{AdminLog.who(caller)} read admin.toml again`)
    if #problems == 0 then
        return "Read admin.toml again."
    end
    return `Read admin.toml again. It has {#problems} problem(s): {table.concat(problems, " ")}`
end

return table.freeze({
    listPlayers = listPlayers,
    admins = admins,
    listRanks = listRanks,
    listMaps = listMaps,
    changeMap = changeMap,
    restart = restart,
    say = say,
    reload = reload,
})
