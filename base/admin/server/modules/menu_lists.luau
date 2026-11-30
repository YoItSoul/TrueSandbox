--!strict

-- ============================================================
-- Admin: the menu's lists, a page at a time
-- ============================================================
-- The Players, Bans, and Ranks pages each show one page of a list,
-- with a search box. The server keeps what each admin is looking at
-- (their View: the search and the first row), and sends that page:
--
--   Players   the players whose names have the search in them, A
--             to Z, 10 to a page, and the one picked on its own
--             (Picked), wherever they are in the list
--   Bans      the bans whose names have it, newest first, 6 to a page
--   Ranks     everyone ranked whose names have it, highest first
--
-- So with 500 players or 1,000 bans, an answer is a page, never the
-- whole list, and no asking costs more than one look through it.
-- (An answer can't be the whole list anyway: a message holds at most
-- 256 of each kind of thing.)
-- ============================================================

local Actions = require("./actions")
local Moving = require("./moving")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local Telling = require("./telling")
local Warnings = require("./warnings")

local ADDRESS_KEY = "address:"

export type View = { search: string, from: number }
export type Views = { players: View, bans: View, ranks: View, picked: string }

-- Which ban a key from the menu means. Bans by address are named
-- by their place in the list instead, so no address ever reaches a
-- player's game.
local function keyOf(entry: Ban, index: number): string
    return entry.accountId or `{ADDRESS_KEY}{index}`
end

local function banWithKey(key: string): Ban?
    for index, entry in Bans.all() do
        if keyOf(entry, index) == key then
            return entry
        end
    end
    return nil
end

local function newView(): View
    return { search = "", from = 1 }
end

local function newViews(): Views
    return { players = newView(), bans = newView(), ranks = newView(), picked = "" }
end

-- What the menu asked to see, kept within bounds. A new search
-- starts at the first page.
local function look(view: View, search: string, from: number)
    local wanted = string.lower(string.sub(search, 1, Shared.LONGEST_SEARCH))
    local first = if from == from and from >= 1 and from < math.huge then math.floor(from) else 1
    view.from = if wanted == view.search then first else 1
    view.search = wanted
end

local function fits(name: string, search: string): boolean
    return search == "" or string.find(string.lower(name), search, 1, true) ~= nil
end

-- The first and last places of the page to show from `count`
-- matches, starting near view.from on a whole page.
local function pageOf(view: View, count: number, perPage: number): (number, number)
    local lastStart = math.max(0, math.ceil(count / perPage) - 1) * perPage + 1
    local first = math.min((view.from - 1) // perPage * perPage + 1, lastStart)
    view.from = first
    return first, math.min(count, first + perPage - 1)
end

-- ============================================================
-- 1. Players
-- ============================================================

local function stateOf(player: ServerPlayer): string
    local mutedChat, mutedVoice = Actions.isMuted(player)
    local parts = {}
    if mutedChat then
        table.insert(parts, "chat muted")
    end
    if mutedVoice then
        table.insert(parts, "voice muted")
    end
    if Moving.isFrozen(player) then
        table.insert(parts, "frozen")
    end
    return table.concat(parts, ", ")
end

local function titleOf(player: ServerPlayer): string
    local rank = Ranks.rankOf(player)
    return if rank then rank.title else ""
end

type Named = { player: ServerPlayer, key: string }

local function isBefore(first: Named, second: Named): boolean
    return first.key < second.key
end

local function sendPlayers(asker: ServerPlayer, view: View)
    local found: { Named } = {}
    for _, player in Players.all() do
        local name = player.name
        if fits(name, view.search) then
            table.insert(found, { player = player, key = `{string.lower(name)}\n{player.matchId}` })
        end
    end
    table.sort(found, isBefore)
    local first, last = pageOf(view, #found, Shared.PLAYERS_PER_PAGE)
    local lists = { matchIds = {}, names = {}, titles = {}, states = {} }
    for index = first, last do
        local player = found[index].player
        table.insert(lists.matchIds, player.matchId)
        table.insert(lists.names, player.name)
        table.insert(lists.titles, titleOf(player))
        table.insert(lists.states, stateOf(player))
    end
    Net.sendTo(Shared.PlayerList, asker, {
        matchIds = lists.matchIds,
        names = lists.names,
        titles = lists.titles,
        states = lists.states,
        total = #found,
        from = first,
    })
end

local function sendPicked(asker: ServerPlayer, matchId: string)
    local player = if matchId ~= "" then Players.get(matchId) else nil
    local account = if player then player.accountId else nil
    Net.sendTo(Shared.Picked, asker, {
        matchId = matchId,
        isHere = player ~= nil,
        name = if player then player.name else "",
        title = if player then titleOf(player) else "",
        accountId = account or "",
        state = if player then stateOf(player) else "",
        canAct = player ~= nil and (player == asker or Ranks.outranks(asker, player)),
        warnings = if account then table.concat(Warnings.linesOf(account), "\n") else "",
    })
end

-- ============================================================
-- 2. Bans
-- ============================================================

local function sendBans(asker: ServerPlayer, view: View)
    local all = Bans.all()
    local found: { number } = {}
    for index = #all, 1, -1 do
        if fits(Telling.bannedName(all[index]), view.search) then
            table.insert(found, index)
        end
    end
    local first, last = pageOf(view, #found, Shared.BANS_PER_PAGE)
    local lists = { keys = {}, names = {}, reasons = {}, ends = {}, bannedBy = {}, notes = {}, appeals = {} }
    for place = first, last do
        local index = found[place]
        local entry = all[index]
        table.insert(lists.keys, keyOf(entry, index))
        table.insert(lists.names, Telling.bannedName(entry))
        table.insert(lists.reasons, entry.reason)
        table.insert(lists.ends, if entry.expiresAt then Telling.readableTime(entry.expiresAt) else "never")
        table.insert(lists.bannedBy, entry.by or "")
        table.insert(lists.notes, entry.note or "")
        local appealed = if entry.appealedAt then Telling.readableTime(entry.appealedAt) else ""
        table.insert(lists.appeals, if entry.appeal then `{appealed}: {entry.appeal}` else "")
    end
    Net.sendTo(Shared.BanList, asker, {
        keys = lists.keys,
        names = lists.names,
        reasons = lists.reasons,
        ends = lists.ends,
        bannedBy = lists.bannedBy,
        notes = lists.notes,
        appeals = lists.appeals,
        total = #found,
        from = first,
    })
end

-- ============================================================
-- 3. Ranks
-- ============================================================

-- Everyone with a rank, here or not, for the Ranks page.
local function sendRanks(asker: ServerPlayer, view: View)
    local namesHere: { [string]: string } = {}
    for _, player in Players.all() do
        if player.accountId then
            namesHere[player.accountId] = player.name
        end
    end
    local found: { Ranks.Ranked } = {}
    for _, ranked in Ranks.everyoneRanked(namesHere) do
        if fits(ranked.name, view.search) then
            table.insert(found, ranked)
        end
    end
    local first, last = pageOf(view, #found, Shared.RANKS_PER_PAGE)
    local lists = { accountIds = {}, names = {}, titles = {}, sources = {}, canChange = {}, isHere = {} }
    local mayChange = Ranks.has(asker, "ranks")
    for index = first, last do
        local ranked = found[index]
        local isBelow = asker.isHost or ranked.rank.level < Ranks.levelOf(asker)
        table.insert(lists.accountIds, ranked.accountId)
        table.insert(lists.names, ranked.name)
        table.insert(lists.titles, ranked.rank.title)
        table.insert(lists.sources, if ranked.isInFile then "admin.toml" else `given by {ranked.by}`)
        table.insert(lists.canChange, mayChange and not ranked.isInFile and isBelow)
        table.insert(lists.isHere, namesHere[ranked.accountId] ~= nil)
    end
    Net.sendTo(Shared.RankList, asker, {
        accountIds = lists.accountIds,
        names = lists.names,
        titles = lists.titles,
        sources = lists.sources,
        canChange = lists.canChange,
        isHere = lists.isHere,
        total = #found,
        from = first,
    })
end

return table.freeze({
    banWithKey = banWithKey,
    newViews = newViews,
    look = look,
    sendPlayers = sendPlayers,
    sendPicked = sendPicked,
    sendBans = sendBans,
    sendRanks = sendRanks,
})
