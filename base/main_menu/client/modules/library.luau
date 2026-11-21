--!strict

-- ============================================================
-- The main menu: the game modes and maps you have
-- ============================================================
-- Everything the menu knows about game modes and maps, from
-- Session, so a mod's new mode or map shows up by itself:
--
--   * the modes, Sandbox first, then by name, each followed by the
--     modes that are part of it (part_of in their mod.toml)
--   * the maps, by name
--   * how a map fits a mode (Session.mapFit): made for it, works,
--     or doesn't fit, and why, in words
--   * the games played lately (Session.recentGames), which the
--     game keeps however a game started
--   * your favorites, which this menu keeps in its Storage
-- ============================================================

local Words = require("./words")

local FIRST_MODE = "sandbox"
local FAVORITES = "favorites"

export type Kind = "mode" | "map"

export type Library = {
    modes: { GameModeDescriptor },
    maps: { MapDescriptor },
    mode: (id: string) -> GameModeDescriptor?,
    map: (id: string) -> MapDescriptor?,
    fit: (modeId: string, mapId: string) -> MapFit,
    fits: (modeId: string, mapId: string) -> boolean,
    whyNot: (modeId: string, mapId: string) -> string,
    fittingMaps: (modeId: string) -> { MapDescriptor },
    games: () -> { RecentGame },
    lastPlayed: (kind: Kind, id: string) -> number?,
    forgetGame: (game: RecentGame) -> (),
    isFavorite: (kind: Kind, id: string) -> boolean,
    toggleFavorite: (kind: Kind, id: string) -> (),
    favoriteCount: (kind: Kind) -> number,
    modeName: (mode: GameModeDescriptor) -> string,
}

type Favorites = { modes: { string }, maps: { string } }

type Named = { read name: string }

local function byName(first: Named, second: Named): boolean
    return string.lower(first.name) < string.lower(second.name)
end

-- Sandbox, then the rest by name; each mode is followed by its parts.
local function orderedModes(): { GameModeDescriptor }
    local all = Session.gameModes()
    table.sort(all, function(first, second)
        if (first.id == FIRST_MODE) ~= (second.id == FIRST_MODE) then
            return first.id == FIRST_MODE
        end
        return byName(first, second)
    end)
    local known: { [string]: boolean } = {}
    for _, mode in all do
        known[mode.id] = true
    end
    local ordered: { GameModeDescriptor } = {}
    for _, mode in all do
        local partOf = mode.partOf
        if partOf and known[partOf] then
            continue
        end
        table.insert(ordered, mode)
        for _, part in all do
            if part.partOf == mode.id then
                table.insert(ordered, part)
            end
        end
    end
    return ordered
end

-- The ids in a saved list, leaving out anything that isn't one.
local function idsIn(saved: any): { string }
    local ids: { string } = {}
    if type(saved) ~= "table" then
        return ids
    end
    for _, id in saved do
        if type(id) == "string" then
            table.insert(ids, id)
        end
    end
    return ids
end

local function readFavorites(): Favorites
    local saved: any = Storage.get(FAVORITES)
    if type(saved) ~= "table" then
        return { modes = {}, maps = {} }
    end
    return { modes = idsIn(saved.modes), maps = idsIn(saved.maps) }
end

local function build(): Library
    local modes = orderedModes()
    local maps = Session.maps()
    table.sort(maps, byName)
    local modesById: { [string]: GameModeDescriptor } = {}
    local mapsById: { [string]: MapDescriptor } = {}
    for _, mode in modes do
        modesById[mode.id] = mode
    end
    for _, map in maps do
        mapsById[map.id] = map
    end
    local fitsByMode: { [string]: { [string]: MapFit } } = {}
    local games = Session.recentGames()
    local favorites = readFavorites()

    local function fit(modeId: string, mapId: string): MapFit
        local known = fitsByMode[modeId]
        if not known then
            known = {}
            fitsByMode[modeId] = known
        end
        local found = known[mapId]
        if not found then
            found = Session.mapFit(modeId, mapId)
            known[mapId] = found
        end
        return found
    end

    local function fits(modeId: string, mapId: string): boolean
        return fit(modeId, mapId).fit ~= "doesnt_fit"
    end

    -- Why a mode can't play on a map, as a short line: "No hiding
    -- props", or "Plays only on its own maps".
    local function whyNot(modeId: string, mapId: string): string
        local missing = fit(modeId, mapId).missing
        if #missing > 0 then
            return `No {Words.thing(missing[1])}`
        end
        return "Plays only on its own maps"
    end

    -- The maps a mode plays on, the ones made for it first.
    local function fittingMaps(modeId: string): { MapDescriptor }
        local made, works = {}, {}
        for _, map in maps do
            local kind = fit(modeId, map.id).fit
            if kind == "made_for" then
                table.insert(made, map)
            elseif kind == "works" then
                table.insert(works, map)
            end
        end
        table.move(works, 1, #works, #made + 1, made)
        return made
    end

    local function lastPlayed(kind: Kind, id: string): number?
        for _, game in games do
            if (kind == "mode" and game.gameMode == id) or (kind == "map" and game.map == id) then
                return game.playedAt
            end
        end
        return nil
    end

    local function forgetGame(game: RecentGame)
        Session.forgetRecentGame(game.gameMode, game.map)
        local index = table.find(games, game)
        if index then
            table.remove(games, index)
        end
    end

    local function listOf(kind: Kind): { string }
        return if kind == "mode" then favorites.modes else favorites.maps
    end

    local function toggleFavorite(kind: Kind, id: string)
        local list = listOf(kind)
        local index = table.find(list, id)
        if index then
            table.remove(list, index)
        else
            table.insert(list, id)
        end
        Storage.set(FAVORITES, { modes = favorites.modes, maps = favorites.maps })
    end

    -- "Heist · Deathmatch" for a mode that's part of another.
    local function modeName(mode: GameModeDescriptor): string
        local partOf = mode.partOf
        local master = if partOf then modesById[partOf] else nil
        return if master then `{master.name} · {mode.name}` else mode.name
    end

    return {
        modes = modes,
        maps = maps,
        mode = function(id)
            return modesById[id]
        end,
        map = function(id)
            return mapsById[id]
        end,
        fit = fit,
        fits = fits,
        whyNot = whyNot,
        fittingMaps = fittingMaps,
        games = function()
            return games
        end,
        lastPlayed = lastPlayed,
        forgetGame = forgetGame,
        isFavorite = function(kind, id)
            return table.find(listOf(kind), id) ~= nil
        end,
        toggleFavorite = toggleFavorite,
        favoriteCount = function(kind)
            return #listOf(kind)
        end,
        modeName = modeName,
    }
end

return table.freeze({ build = build })
