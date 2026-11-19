--!strict

-- ============================================================
-- The main menu: which servers show, in what order
-- ============================================================
-- Plain functions, no widgets, so they're easy to read and test:
--
--   matching      the servers that pass the search and filters
--   sorted        your favorites first, then in the order the
--                 player picked: most players, lowest ping, or name
--   bestToJoin    the server Quick join picks
--   modeNames     the game modes on the list, busiest first, for
--                 the mode filter
--   tagNames      the tags on the list, the most used first, for
--                 the tag filter
--
-- Every text here came from a server, so the search compares
-- plain letters (string.find with plain = true): a server can't
-- name itself something that breaks the search.
-- ============================================================

local NO_PING = math.huge
local GOOD_PING_SECONDS = 0.15
local MOST_MODE_NAMES = 12
local MOST_TAG_NAMES = 12

export type SortOrder = "players" | "ping" | "name"

export type Filters = {
    search: string,
    mode: string?,
    tag: string?,
    favoritesOnly: boolean,
    hideFull: boolean,
    hideEmpty: boolean,
    hideLocked: boolean,
}

local function pingOf(server: ListedServer): number
    return server.pingSeconds or NO_PING
end

-- A favorite that hasn't answered yet holds 0, so it's never
-- picked to join as if it had room.
local function isFull(server: ListedServer): boolean
    return server.players >= server.mostPlayers
end

local function mentions(server: ListedServer, words: string): boolean
    if words == "" then
        return true
    end
    for _, text in { server.title, server.gameMode, server.subName, server.map } do
        if text and string.find(string.lower(text), words, 1, true) then
            return true
        end
    end
    for _, tag in server.tags do
        if string.find(tag, words, 1, true) then
            return true
        end
    end
    return false
end

local function passes(server: ListedServer, filters: Filters, words: string): boolean
    return not (filters.hideFull and isFull(server))
        and not (filters.hideEmpty and server.players == 0)
        and not (filters.hideLocked and server.hasPassword)
        and not (filters.favoritesOnly and not server.isFavorite)
        and (filters.mode == nil or server.gameMode == filters.mode)
        and (filters.tag == nil or table.find(server.tags, filters.tag) ~= nil)
        and mentions(server, words)
end

local function matching(servers: { ListedServer }, filters: Filters): { ListedServer }
    local words = string.lower(filters.search)
    local kept: { ListedServer } = {}
    for _, server in servers do
        if passes(server, filters, words) then
            table.insert(kept, server)
        end
    end
    return kept
end

local function byPlayers(a: ListedServer, b: ListedServer): boolean
    if a.players ~= b.players then
        return a.players > b.players
    end
    if pingOf(a) ~= pingOf(b) then
        return pingOf(a) < pingOf(b)
    end
    return string.lower(a.title) < string.lower(b.title)
end

local function byPing(a: ListedServer, b: ListedServer): boolean
    if pingOf(a) ~= pingOf(b) then
        return pingOf(a) < pingOf(b)
    end
    return byPlayers(a, b)
end

local function byName(a: ListedServer, b: ListedServer): boolean
    local first, second = string.lower(a.title), string.lower(b.title)
    if first ~= second then
        return first < second
    end
    return byPlayers(a, b)
end

local ORDERS: { [SortOrder]: (ListedServer, ListedServer) -> boolean } =
    { players = byPlayers, ping = byPing, name = byName }

-- Your favorites are the servers you come back to, so they come
-- first whatever the order.
local function sorted(servers: { ListedServer }, order: SortOrder): { ListedServer }
    local copy = table.clone(servers)
    local inOrder = ORDERS[order]
    table.sort(copy, function(a, b)
        if a.isFavorite ~= b.isFavorite then
            return a.isFavorite
        end
        return inOrder(a, b)
    end)
    return copy
end

-- Like Team Fortress 2's Quickplay: somewhere people are playing,
-- with room for you, no password, and a ping that feels fine, and
-- of those the busiest. Servers that didn't answer count as far.
local function quickJoinRank(server: ListedServer): number
    local hasPeople = if server.players > 0 then 2 else 0
    local isNear = if pingOf(server) <= GOOD_PING_SECONDS then 1 else 0
    return hasPeople + isNear
end

local function isBetterToJoin(a: ListedServer, b: ListedServer): boolean
    local rankA, rankB = quickJoinRank(a), quickJoinRank(b)
    if rankA ~= rankB then
        return rankA > rankB
    end
    return byPlayers(a, b)
end

local function bestToJoin(servers: { ListedServer }): ListedServer?
    local best: ListedServer? = nil
    for _, server in servers do
        local isOpen = not server.hasPassword and not isFull(server)
        if isOpen and (best == nil or isBetterToJoin(server, best)) then
            best = server
        end
    end
    return best
end

-- The names with the most weight first (then by name), at most
-- `most` of them.
local function heaviest(weights: { [string]: number }, most: number): { string }
    local names: { string } = {}
    for name in weights do
        table.insert(names, name)
    end
    table.sort(names, function(a, b)
        if weights[a] ~= weights[b] then
            return weights[a] > weights[b]
        end
        return a < b
    end)
    return { table.unpack(names, 1, math.min(#names, most)) }
end

local function modeNames(servers: { ListedServer }): { string }
    local playersIn: { [string]: number } = {}
    for _, server in servers do
        local mode = server.gameMode
        if mode then
            playersIn[mode] = (playersIn[mode] or 0) + server.players
        end
    end
    return heaviest(playersIn, MOST_MODE_NAMES)
end

local function tagNames(servers: { ListedServer }): { string }
    local serversWith: { [string]: number } = {}
    for _, server in servers do
        for _, tag in server.tags do
            serversWith[tag] = (serversWith[tag] or 0) + 1
        end
    end
    return heaviest(serversWith, MOST_TAG_NAMES)
end

return table.freeze({
    matching = matching,
    sorted = sorted,
    bestToJoin = bestToJoin,
    modeNames = modeNames,
    tagNames = tagNames,
})
