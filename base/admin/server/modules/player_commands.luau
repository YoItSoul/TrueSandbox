--!strict

-- ============================================================
-- Admin: commands about one player
-- ============================================================
-- Each takes who typed it (nil for the server window) and the
-- typed words, works out what was meant, and hands it to the
-- actions, which check the rank. Each gives back the sentence to
-- show whoever typed it.
-- ============================================================

local Actions = require("./actions")
local CommandWords = require("./command_words")
local Moving = require("./moving")
local Ranks = require("./ranks")
local ServerActions = require("./server_actions")
local Shared = require("../../shared/admin")
local Spectating = require("./spectating")
local Targets = require("./targets")
local Telling = require("./telling")
local Told = require("../../shared/told")
local Warnings = require("./warnings")

local ACCOUNT_START = "key:"
local BAN_HELP = "Type ban <player> <length> <reason> [note]. Lengths: 30m, 2h, 1d, 1w, "
    .. "forever. Reasons: cheating, harassment, griefing, hate, sexual, childsafety, other."

-- Lines one after another with "; " between, each translated.
local function listed(lines: { Told.Told }): Told.Said
    local parts: { Told.Said } = {}
    for index, line in lines do
        local part: Told.Said = if index < #lines then Told.make("{line};", { line = line }) else line
        table.insert(parts, part)
    end
    return Told.join(parts)
end

local function kick(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onOne(caller, words, function(player)
        return Actions.kick(caller, player, CommandWords.rest(words, 2))
    end)
end

-- Bans someone here, someone who left lately, or any account id
-- (say, from a report): those last two by their account only.
local function ban(caller: ServerPlayer?, words: { string }): Telling.Said
    local length = CommandWords.lengthOf(words[2])
    local reason = Shared.REASON_WORDS[string.lower(words[3] or "")]
    if not length.isLength or not reason then
        return Told.make(BAN_HELP)
    end
    local note = CommandWords.rest(words, 4)
    local who = words[1] or ""
    local found = Targets.find(who, caller, false)
    local leaver = if found.problem then Targets.recentLeaver(who) else nil
    if leaver then
        return Actions.banAccount(caller, leaver.accountId, leaver.name, length.seconds, reason, note)
    elseif found.problem and string.sub(who, 1, #ACCOUNT_START) == ACCOUNT_START then
        return Actions.banAccount(caller, who, who, length.seconds, reason, note)
    end
    return CommandWords.onOne(caller, words, function(player)
        return Actions.ban(caller, player, length.seconds, reason, note)
    end)
end

local function unban(caller: ServerPlayer?, words: { string }): Telling.Said
    local typed = CommandWords.rest(words, 1)
    local wanted = string.lower(typed)
    for _, entry in Bans.all() do
        local isIt = string.lower(Telling.bannedName(entry)) == wanted or entry.accountId == typed or entry.address == typed
        if isIt then
            return Actions.unban(caller, entry)
        end
    end
    return Told.make('Nobody called "{typed}" is banned. Type bans to see the list.', { typed = typed })
end

local function listBans(caller: ServerPlayer?, _words: { string }): Telling.Said
    if not Ranks.has(caller, "ban") and not Ranks.has(caller, "unban") then
        return Told.make("Your rank can't see the bans.")
    end
    local lines: { Told.Told } = {}
    for _, entry in Bans.all() do
        local ends = if entry.expiresAt
            then Told.make("until {time}", { time = Telling.readableTime(entry.expiresAt) })
            else Told.make("for good")
        table.insert(lines, Told.make("{name}: {reason}, {ends}, by {by}", {
            name = Telling.bannedName(entry),
            reason = entry.reason,
            ends = ends,
            by = entry.by or Told.make("the server"),
        }))
    end
    return if #lines == 0 then Told.make("Nobody is banned.") else listed(lines)
end

-- mute <player> [length] [chat or voice], in any order after the name.
local function mute(caller: ServerPlayer?, words: { string }): Telling.Said
    local seconds: number? = nil
    local kind: Actions.MuteKind = "both"
    for index = 2, #words do
        local word = string.lower(words[index])
        local length = CommandWords.lengthOf(word)
        if word == "chat" then
            kind = "chat"
        elseif word == "voice" then
            kind = "voice"
        elseif length.isLength then
            seconds = length.seconds
        end
    end
    return CommandWords.onEach(caller, words, true, function(player)
        return Actions.mute(caller, player, kind, seconds)
    end)
end

local function unmute(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onEach(caller, words, true, function(player)
        return Actions.unmute(caller, player)
    end)
end

local function bring(caller: ServerPlayer?, words: { string }): Telling.Said
    local found = Targets.find(words[1] or "", caller, true)
    return found.problem or Moving.bring(caller, found.players)
end

local function goTo(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onOne(caller, words, function(player)
        return Moving.goTo(caller, player)
    end)
end

local function sendBack(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onEach(caller, words, true, function(player)
        return Moving.sendBack(caller, player)
    end)
end

local function freeze(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onEach(caller, words, true, function(player)
        return Moving.freeze(caller, player)
    end)
end

local function unfreeze(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onEach(caller, words, true, function(player)
        return Moving.unfreeze(caller, player)
    end)
end

local function cleanup(caller: ServerPlayer?, words: { string }): Telling.Said
    return CommandWords.onOne(caller, words, function(player)
        return Moving.cleanup(caller, player)
    end)
end

-- rank <player> <rank> [confirm]: confirm is needed for ranks that
-- can give ranks themselves, like superadmin. A key: id changes the rank
-- of someone who isn't here (one given in the game).
-- rank bea moderator [30d] [confirm]: the length and confirm can
-- come in either order.
local function rank(caller: ServerPlayer?, words: { string }): Telling.Said
    local confirmed = false
    local seconds: number? = nil
    for index = 3, #words do
        local length = CommandWords.lengthOf(words[index])
        confirmed = confirmed or string.lower(words[index]) == "confirm"
        seconds = if length.isLength then length.seconds else seconds
    end
    local who = words[1] or ""
    local found = Targets.find(who, caller, false)
    if found.problem and string.sub(who, 1, #ACCOUNT_START) == ACCOUNT_START then
        return ServerActions.setRankOf(caller, who, string.lower(words[2] or ""), confirmed, seconds)
    end
    return CommandWords.onOne(caller, words, function(player)
        return ServerActions.setRank(caller, player, string.lower(words[2] or ""), confirmed, seconds)
    end)
end

-- spectate <player> watches them; spectate on its own flies free.
local function spectate(caller: ServerPlayer?, words: { string }): Telling.Said
    if not words[1] then
        return Spectating.fly(caller)
    end
    return CommandWords.onOne(caller, words, function(player)
        return Spectating.watch(caller, player)
    end)
end

local function unspectate(caller: ServerPlayer?, _words: { string }): Telling.Said
    return Spectating.stop(caller)
end

-- Someone here, someone who just left, or any key: id. Those last
-- two see the warning when they next join.
local function warn(caller: ServerPlayer?, words: { string }): Telling.Said
    local who = words[1] or ""
    local reason = CommandWords.rest(words, 2)
    local found = Targets.find(who, caller, false)
    local leaver = if found.problem then Targets.recentLeaver(who) else nil
    if leaver then
        return Warnings.warnAccount(caller, leaver.accountId, leaver.name, reason)
    elseif found.problem and string.sub(who, 1, #ACCOUNT_START) == ACCOUNT_START then
        return Warnings.warnAccount(caller, who, who, reason)
    end
    return CommandWords.onOne(caller, words, function(player)
        return Warnings.warn(caller, player, reason)
    end)
end

-- Whose account a typed name means: someone here, someone who just
-- left, or a key: id. With no account, the last is why not.
local function accountNamed(caller: ServerPlayer?, who: string): (string?, string, Telling.Said)
    local found = Targets.find(who, caller, false)
    if not found.problem and found.players[1].accountId then
        return found.players[1].accountId, found.players[1].name, ""
    end
    local leaver = Targets.recentLeaver(who)
    if leaver then
        return leaver.accountId, leaver.name, ""
    end
    if string.sub(who, 1, #ACCOUNT_START) == ACCOUNT_START then
        return who, who, ""
    end
    return nil, who, found.problem or Told.make('Nobody called "{name}" is here.', { name = who })
end

local function warnings(caller: ServerPlayer?, words: { string }): Telling.Said
    if caller and not Telling.isStaff(caller) then
        return Told.make("Only admins see warnings.")
    end
    local account, name, problem = accountNamed(caller, words[1] or "")
    if not account then
        return problem
    end
    local lines = Warnings.linesOf(account)
    if #lines == 0 then
        return Told.make("{name} has no warnings.", { name = name })
    elseif not caller then
        return `{name}: {table.concat(lines, "\n")}`
    end
    local told = listed(Warnings.toldLinesOf(account))
    return Told.make("{name}: {warnings}", { name = name, warnings = told })
end

local function unwarn(caller: ServerPlayer?, words: { string }): Telling.Said
    local account, name, problem = accountNamed(caller, words[1] or "")
    if not account then
        return problem
    end
    return Warnings.unwarn(caller, account, name)
end

return table.freeze({
    spectate = spectate,
    unspectate = unspectate,
    warn = warn,
    warnings = warnings,
    unwarn = unwarn,
    kick = kick,
    ban = ban,
    unban = unban,
    listBans = listBans,
    mute = mute,
    unmute = unmute,
    bring = bring,
    goTo = goTo,
    sendBack = sendBack,
    freeze = freeze,
    unfreeze = unfreeze,
    cleanup = cleanup,
    rank = rank,
})
