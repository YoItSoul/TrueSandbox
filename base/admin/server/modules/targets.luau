--!strict

-- ============================================================
-- Admin: who a typed command means
-- ============================================================
-- Commands name people the way admins type them:
--
--   bea          a name, or the start of one ("be" finds Bea if
--                nobody else's name starts that way)
--   "Bea Smith"  a name with spaces, in quotes
--   key:3f9a...  an account id, exact
--   ^            yourself
--   @            whoever you're looking at
--   *            everyone (only for commands that allow it)
--   #moderator   everyone with that rank (where * is allowed)
--   +builder     everyone holding that role (where * is allowed)
--
-- When a name fits more than one person, nothing happens and the
-- admin is told who it fits (the first few, on a big server), so a
-- typo never hits the wrong person. Two people can have the very
-- same name; then only their id tells them apart.
--
-- People who left recently are remembered (name and account id) so
-- "ban bea 1d griefing" still works on someone who griefed and ran.
-- That ban is by account only: mods never see anyone's address.
--
-- Asking the game for everyone (Players.all) takes a few
-- milliseconds with a thousand players, so this keeps its own list
-- of who's here, with their names already in lowercase, as people
-- join and leave. Looking a name up then never asks the game.
-- ============================================================

local Ranks = require("./ranks")
local Told = require("../../shared/told")

export type Leaver = { name: string, accountId: string }
export type Found = { players: { ServerPlayer }, problem: Told.Said? }

type Here = { player: ServerPlayer, name: string, lowered: string, accountId: string?, matchId: string }

local MOST_LEAVERS = 30
local LOOK_RANGE = 200
local MOST_NAMES_LISTED = 8

local leavers: { Leaver } = {}
-- Who's here, in the order they joined.
local here: { Here } = {}
local isHere: { [string]: boolean } = {}

local function lowered(text: string): string
    return string.lower(text)
end

local function playersOf(list: { Here }): { ServerPlayer }
    local players: { ServerPlayer } = {}
    for _, each in list do
        table.insert(players, each.player)
    end
    return players
end

-- A few of the names a typed name fits, for "fits 40 people: ...".
local function someNames(list: { Here }): Told.Value
    local names = {}
    for index = 1, math.min(#list, MOST_NAMES_LISTED) do
        table.insert(names, list[index].name)
    end
    local more = #list - #names
    local listed = table.concat(names, ", ")
    return if more > 0 then Told.make("{names}, and {more} more", { names = listed, more = more }) else listed
end

local function byName(text: string): Found
    local wanted = lowered(text)
    local exact, starting, inside = {}, {}, {}
    for _, each in here do
        local name = each.lowered
        if name == wanted then
            table.insert(exact, each)
        elseif string.sub(name, 1, #wanted) == wanted then
            table.insert(starting, each)
        elseif string.find(name, wanted, 1, true) then
            table.insert(inside, each)
        end
    end
    local best = if #exact > 0 then exact elseif #starting > 0 then starting else inside
    if #best == 0 then
        return { players = {}, problem = Told.make('Nobody here is called "{typed}".', { typed = text }) }
    elseif #exact > 1 then
        return { players = {}, problem = Told.make(
            '{count} people here are called "{typed}". Right-click the one you mean on the scoreboard, or name them by their id (key:...).',
            { count = #exact, typed = text }
        ) }
    elseif #best > 1 then
        return { players = {}, problem = Told.make(
            '"{typed}" fits {count} people: {names}. Type more of the name.',
            { typed = text, count = #best, names = someNames(best) }
        ) }
    end
    return { players = playersOf(best) }
end

local function lookedAt(caller: ServerPlayer?): Found
    if not caller then
        local problem = Told.make("@ means who you're looking at, so it only works in the game.")
        return { players = {}, problem = problem }
    end
    local options: RaycastOptions = { range = LOOK_RANGE, ignore = { caller } }
    local hit = Physics.raycast(caller.eyePosition, caller.lookDirection, options)
    local player = if hit and hit.entity then Players.fromEntity(hit.entity) else nil
    if not player then
        return { players = {}, problem = Told.make("You're not looking at anyone.") }
    end
    return { players = { player } }
end

-- Everyone with a rank, by its name ("#moderator"), or holding a role
-- ("+builder", or another mod's "+mod:role"). Each command still
-- checks every one of them against the caller's rank, as it does for
-- "*", so a moderator's "#admin" does nothing to the admins.
local function withRank(name: string): Found
    local wanted = lowered(name)
    local isRank = false
    for _, rank in Ranks.sorted() do
        isRank = isRank or rank.name == wanted
    end
    if not isRank then
        return { players = {}, problem = Told.make("There's no rank called \"{name}\".", { name = name }) }
    end
    local players: { ServerPlayer } = {}
    for _, each in here do
        local rank = Ranks.rankOf(each.player)
        if rank and rank.name == wanted then
            table.insert(players, each.player)
        end
    end
    if #players == 0 then
        return { players = {}, problem = Told.make("Nobody here has the rank {name}.", { name = name }) }
    end
    return { players = players }
end

local function withRole(name: string): Found
    local known, role = pcall(Roles.get, name)
    if not known or not role then
        return { players = {}, problem = Told.make("There's no role called \"{name}\".", { name = name }) }
    end
    local players: { ServerPlayer } = {}
    for _, each in here do
        if each.player:hasRole(role.name) then
            table.insert(players, each.player)
        end
    end
    if #players == 0 then
        return { players = {}, problem = Told.make("Nobody here holds the role {name}.", { name = name }) }
    end
    return { players = players }
end

local GROUPS: { [string]: (name: string) -> Found } = {
    ["#"] = withRank,
    ["+"] = withRole,
}

-- Everyone a piece of typed text means. allowsEveryone lets "*",
-- "#rank", and "+role" through, for commands where that's safe
-- (bring, freeze, mute).
local function find(text: string, caller: ServerPlayer?, allowsEveryone: boolean): Found
    if text == "" then
        local problem = Told.make("Say who: a name, ^ for yourself, or @ for who you're looking at.")
        return { players = {}, problem = problem }
    elseif text == "^" then
        if not caller then
            return { players = {}, problem = Told.make("^ means yourself, so it only works in the game.") }
        end
        return { players = { caller } }
    elseif text == "@" then
        return lookedAt(caller)
    elseif text == "*" then
        if not allowsEveryone then
            return { players = {}, problem = Told.make("* (everyone) isn't allowed for this command.") }
        end
        return { players = Players.all() }
    elseif GROUPS[string.sub(text, 1, 1)] and #text > 1 then
        if not allowsEveryone then
            return { players = {}, problem = Told.make(
                "{typed} means a group of people, which isn't allowed for this command.",
                { typed = text }
            ) }
        end
        return GROUPS[string.sub(text, 1, 1)](string.sub(text, 2))
    elseif string.sub(text, 1, 4) == "key:" then
        for _, each in here do
            if each.accountId == text then
                return { players = { each.player } }
            end
        end
        return { players = {}, problem = Told.make("Nobody here has the id {id}.", { id = text }) }
    end
    return byName(text)
end

-- Someone who left lately, by name or account id, for bans after
-- they've gone.
local function recentLeaver(text: string): Leaver?
    local wanted = lowered(text)
    for index = #leavers, 1, -1 do
        local leaver = leavers[index]
        if leaver.accountId == text or lowered(leaver.name) == wanted then
            return leaver
        end
    end
    return nil
end

local function arrived(player: ServerPlayer)
    if isHere[player.matchId] then
        return
    end
    isHere[player.matchId] = true
    local name = player.name
    table.insert(here, {
        player = player,
        name = name,
        lowered = lowered(name),
        accountId = player.accountId,
        matchId = player.matchId,
    })
end

local function remember(player: ServerPlayer)
    isHere[player.matchId] = nil
    for index, each in here do
        if each.matchId == player.matchId then
            table.remove(here, index)
            break
        end
    end
    local accountId = player.accountId
    if not accountId then
        return
    end
    table.insert(leavers, { name = player.name, accountId = accountId })
    if #leavers > MOST_LEAVERS then
        table.remove(leavers, 1)
    end
end

-- Starts keeping the list of who's here, with everyone here already.
local function listen()
    for _, player in Players.all() do
        arrived(player)
    end
    Events.PlayerJoined:connect(arrived)
end

-- Splits typed text into words, keeping "quoted names" together.
local function words(text: string): { string }
    local found = {}
    local rest = text
    while rest ~= "" do
        rest = string.match(rest, "^%s*(.-)$") or ""
        if string.sub(rest, 1, 1) == '"' then
            local quoted, after = string.match(rest, '^"([^"]*)"?(.*)$')
            table.insert(found, quoted or "")
            rest = after or ""
        elseif rest ~= "" then
            local word, after = string.match(rest, "^(%S+)(.*)$")
            table.insert(found, word or "")
            rest = after or ""
        end
    end
    return found
end

return table.freeze({
    find = find,
    listen = listen,
    recentLeaver = recentLeaver,
    remember = remember,
    words = words,
})
