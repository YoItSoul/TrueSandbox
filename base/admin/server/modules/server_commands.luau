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
local Told = require("../../shared/told")

-- Lines with "; " between, as the parts of one Told.
local function withSemicolons(lines: { Told.Said }): { Told.Said }
    local parts: { Told.Said } = {}
    for index, line in lines do
        local isLast = index == #lines
        table.insert(parts, if isLast then line elseif type(line) == "string" then line .. ";" else Told.make("{line};", { line = line }))
    end
    return parts
end

local function playerLine(player: ServerPlayer): Told.Told
    local rank = Ranks.rankOf(player)
    local source = Ranks.sourceOf(player)
    local values: { [string]: Told.Value } = {
        name = player.name,
        account = player.accountId or Told.make("(no id)"),
        title = if rank then rank.title else Told.make("Player"),
        source = source,
    }
    return Told.make(if source ~= "" then "{name}  {account}  {title} ({source})" else "{name}  {account}  {title}", values)
end

local function listPlayers(caller: ServerPlayer?, _words: { string }): Telling.Said
    if caller and not Telling.isStaff(caller) then
        return Told.make("Only admins see everyone's ids. Type /admins to see who the admins are.")
    end
    local lines: { Told.Said } = {}
    for _, player in Players.all() do
        local line = playerLine(player)
        table.insert(lines, if caller then line else Told.text(line))
    end
    if #lines == 0 then
        return Told.make("Nobody is on the server.")
    elseif not caller then
        return table.concat(lines :: { any }, "\n")
    end
    return Told.join(withSemicolons(lines))
end

local function tellAdmins(caller: ServerPlayer?, message: string): Telling.Said
    local line = `To admins from {Actions.byName(caller)}: {message}`
    Log.info(line)
    local from: Told.Value = if caller then caller.name else Told.make("The server")
    local told = Told.make("To admins from {name}: {message}", { name = from, message = message })
    local reached = 0
    for _, player in Players.all() do
        if Telling.isStaff(player) and player ~= caller then
            Telling.tellLine(player, told)
            reached += 1
        end
    end
    AdminLog.record(`{AdminLog.who(caller)} wrote to the admins: {message}`)
    if reached == 0 then
        return Told.make("No admins are on right now. Your message is in the server's log.")
    end
    return Told.make("Sent to the admins.")
end

local function admins(caller: ServerPlayer?, words: { string }): Telling.Said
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
        return Told.make("No admins are on right now.")
    end
    return Told.make("Admins on now: {admins}. Type /admins <message> to ask them for help.", { admins = table.concat(online, ", ") })
end

local function listRanks(_caller: ServerPlayer?, _words: { string }): Telling.Said
    local lines: { Told.Said } = {}
    for _, rank in Ranks.sorted() do
        local powers = {}
        for _, power in Shared.POWERS do
            if rank.powers[power] then
                table.insert(powers, power)
            end
        end
        local values = { rank = rank.name, level = rank.level, powers = table.concat(powers, ", ") }
        table.insert(lines, Told.make("{rank} (level {level}): {powers}", values))
    end
    return Told.join(withSemicolons(lines))
end

local function listMaps(_caller: ServerPlayer?, _words: { string }): string
    local lines = {}
    for _, gameMode in Session.gameModes() do
        table.insert(lines, `{gameMode.id}: {table.concat(gameMode.maps, ", ")}`)
    end
    return table.concat(lines, "; ")
end

-- map <map> [game mode]: without a game mode, keeps the one playing.
local function changeMap(caller: ServerPlayer?, words: { string }): Telling.Said
    local current = Session.current()
    local gameMode = words[2] or (if current then current.gameMode.id else "")
    if not words[1] then
        return Told.make("Type map <map> [game mode]. Type maps to see them.")
    end
    return ServerActions.changeMap(caller, gameMode, words[1])
end

local function restart(caller: ServerPlayer?, _words: { string }): Telling.Said
    return ServerActions.restart(caller)
end

local function say(caller: ServerPlayer?, words: { string }): Telling.Said
    return ServerActions.say(caller, CommandWords.rest(words, 1))
end

local function reload(caller: ServerPlayer?, _words: { string }): Telling.Said
    if not Ranks.has(caller, "ranks") then
        return Told.make("Your rank can't reload admin.toml.")
    end
    local problems = Ranks.reload()
    PermissionAnswers.follow(Ranks.decidesPermissions())
    for _, player in Players.all() do
        Telling.showRank(player)
    end
    AdminLog.record(`{AdminLog.who(caller)} read admin.toml again`)
    if #problems == 0 then
        return Told.make("Read admin.toml again.")
    end
    local found = { number = #problems, problems = table.concat(problems, " ") }
    return Told.make("Read admin.toml again. It has {number} problem(s): {problems}", found)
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
