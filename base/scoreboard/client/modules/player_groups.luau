--!strict

-- ============================================================
-- The scoreboard: who goes under which heading
-- ============================================================
-- Players are listed in groups, each with a heading and a count:
--
--   - A game mode's groups, when it posts "scoreboard:groups" (see
--     requests.luau). Traitor lists Alive, Missing, Confirmed dead,
--     and Watching, as far as everyone may know.
--   - Otherwise one group per team ("Blue team"), when there are
--     teams, and "No team" for anyone without one.
--   - Otherwise everyone under "Players".
--
-- Only what this game was allowed to see goes in: player values the
-- server shared, and deaths this game was told about. A "from" group
-- (Missing) only fills while you're dead yourself, since only the
-- dead hear of every death; for the living it stays empty, so the
-- scoreboard never gives away a body nobody has found.
--
-- A mode's first group is the players still in play; names in the
-- groups after it are greyed. That goes by group, never by what this
-- game knows of deaths, so a greyed name can't give away a body.
--
-- Empty groups aren't shown. Inside a group, the most kills come
-- first, then the fewest deaths, then names A to Z (the names shown,
-- so streamer mode doesn't give away anyone's real name by order).
--
-- A search keeps only the players whose shown name has those
-- letters in it, and each heading counts the ones it kept. It looks
-- at the shown name too, so typing a real name in streamer mode
-- can't tell you which "Player 3" that is.
--
-- With hundreds playing, sorting asks each player for the same
-- values again and again. So each player's kills, deaths, and shown
-- name are read once (Ranked), and the sort compares those.
-- ============================================================

local Requests = require("./requests")

local TEAM = "team"
local NO_TEAM = "No team"
local EVERYONE = "Players"
local OTHERS = "Others"

export type Group = { title: string, players: { Player }, isFaded: boolean }

local function number(player: Player, key: string): number
    return player:getValue(key, 0)
end

local function text(player: Player, key: string): string?
    local value = player:getValue(key)
    return if type(value) == "string" then value else nil
end

type Ranked = { player: Player, kills: number, deaths: number, name: string }

local function rankedOf(player: Player): Ranked
    return {
        player = player,
        kills = number(player, "scoreboard:kills"),
        deaths = number(player, "scoreboard:deaths"),
        name = player.shownName,
    }
end

local function isBefore(first: Ranked, second: Ranked): boolean
    if first.kills ~= second.kills then
        return first.kills > second.kills
    end
    if first.deaths ~= second.deaths then
        return first.deaths < second.deaths
    end
    return first.name < second.name
end

-- The group's players that fit the search, in the order to show them.
local function sortedMatches(players: { Player }, query: string): { Player }
    local ranked: { Ranked } = {}
    for _, player in players do
        local each = rankedOf(player)
        if query == "" or string.find(string.lower(each.name), query, 1, true) then
            table.insert(ranked, each)
        end
    end
    table.sort(ranked, isBefore)
    local sorted: { Player } = {}
    for index, each in ranked do
        sorted[index] = each.player
    end
    return sorted
end

local function byTeam(players: { Player }): { Group }
    local teams: { [string]: { Player } } = {}
    local names: { string } = {}
    local loners: { Player } = {}
    for _, player in players do
        local team = text(player, TEAM)
        if not team or team == "" then
            table.insert(loners, player)
            continue
        end
        if not teams[team] then
            teams[team] = {}
            table.insert(names, team)
        end
        table.insert(teams[team], player)
    end
    if #names == 0 then
        return { { title = EVERYONE, players = loners, isFaded = false } }
    end
    table.sort(names)
    local groups: { Group } = {}
    for _, name in names do
        table.insert(groups, { title = `{name} team`, players = teams[name], isFaded = false })
    end
    table.insert(groups, { title = NO_TEAM, players = loners, isFaded = false })
    return groups
end

-- Moves the players this game knows are dead from one group to another.
local function takeTheDead(from: { Player }, into: { Player })
    for index = #from, 1, -1 do
        if not from[index].isAlive then
            table.insert(into, table.remove(from, index) :: Player)
        end
    end
end

local function byRules(players: { Player }, grouping: Requests.Grouping, isViewerDead: boolean): { Group }
    local byId: { [string]: { Player } } = {}
    for _, rule in grouping.groups do
        byId[rule.id] = {}
    end
    local others: { Player } = {}
    for _, player in players do
        local list = byId[text(player, grouping.value) or ""]
        table.insert(list or others, player)
    end
    for _, rule in grouping.groups do
        local from = if rule.from then byId[rule.from] else nil
        if from and isViewerDead then
            takeTheDead(from, byId[rule.id])
        end
    end
    local groups: { Group } = {}
    for index, rule in grouping.groups do
        table.insert(groups, { title = rule.title, players = byId[rule.id], isFaded = index > 1 })
    end
    table.insert(groups, { title = OTHERS, players = others, isFaded = true })
    return groups
end

local function withoutEmpty(groups: { Group }, query: string): { Group }
    local kept: { Group } = {}
    for _, group in groups do
        group.players = sortedMatches(group.players, query)
        if #group.players > 0 then
            table.insert(kept, group)
        end
    end
    return kept
end

-- Everyone whose shown name has `search` in it (any case; "" for
-- everyone), in groups, in the order to show them.
local function of(players: { Player }, isViewerDead: boolean, search: string?): { Group }
    local grouping = Requests.grouping()
    local groups = if grouping then byRules(players, grouping, isViewerDead) else byTeam(players)
    return withoutEmpty(groups, string.lower(search or ""))
end

return table.freeze({ of = of })
