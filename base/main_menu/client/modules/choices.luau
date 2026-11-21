--!strict

-- ============================================================
-- The main menu: your next game
-- ============================================================
-- The game mode, the map, and who can play, as the three tiles
-- show them. They're kept in this menu's Storage each time they
-- change, so the menu opens on them next time. The first time,
-- they come from the last game played (Session.recentGames), or
-- Sandbox on its own map. A password is never kept.
--
-- A mode and a map always fit each other here: picking a mode the
-- map doesn't fit moves to a map it plays on, and says so.
-- ============================================================

local Library = require("./library")

local SAVED = "nextGame"
local FIRST_MODE = "sandbox"
local USUAL_MOST_PLAYERS = 8
local LARGEST_MOST_PLAYERS = 64
local VOICE_QUALITIES: { VoiceQuality } = { "low", "standard", "high", "studio" }

export type Choice = {
    gameMode: string?,
    map: string?,
    hosted: boolean,
    listed: boolean,
    mostPlayers: number,
    voiceQuality: VoiceQuality,
    rating: AgeRating?,
}

local function usual(): Choice
    return {
        gameMode = nil,
        map = nil,
        hosted = false,
        listed = true,
        mostPlayers = USUAL_MOST_PLAYERS,
        voiceQuality = "standard",
        rating = nil,
    }
end

-- A map the mode plays on: the one asked for if it fits, else the
-- mode's own map, else the first that fits (made for it first).
local function mapFor(library: Library.Library, modeId: string, asked: string?): string?
    if asked and library.map(asked) and library.fits(modeId, asked) then
        return asked
    end
    local mode = library.mode(modeId)
    local own = if mode then mode.defaultMap else nil
    if own and library.map(own) and library.fits(modeId, own) then
        return own
    end
    local first = library.fittingMaps(modeId)[1]
    return if first then first.id else nil
end

local function readSaved(choice: Choice)
    local saved: any = Storage.get(SAVED)
    if type(saved) ~= "table" then
        return
    end
    choice.gameMode = if type(saved.gameMode) == "string" then saved.gameMode else nil
    choice.map = if type(saved.map) == "string" then saved.map else nil
    choice.hosted = saved.hosted == true
    choice.listed = saved.listed ~= false
    if type(saved.mostPlayers) == "number" then
        choice.mostPlayers = math.clamp(math.floor(saved.mostPlayers), 2, LARGEST_MOST_PLAYERS)
    end
    if table.find(VOICE_QUALITIES, saved.voiceQuality) then
        choice.voiceQuality = saved.voiceQuality
    end
    choice.rating = if saved.rating == "13+" or saved.rating == "16+" then saved.rating else nil
end

local function readLastGame(choice: Choice, library: Library.Library)
    local last = library.games()[1]
    if not last then
        return
    end
    choice.gameMode = last.gameMode
    choice.map = last.map
    choice.hosted = last.hosted
    choice.listed = last.listed or not last.hosted
    choice.mostPlayers = last.mostPlayers or USUAL_MOST_PLAYERS
end

-- Makes the choice one that can be played: an installed mode, and
-- a map it fits.
local function settle(choice: Choice, library: Library.Library)
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    if not mode then
        mode = library.mode(FIRST_MODE) or library.modes[1]
    end
    choice.gameMode = if mode then mode.id else nil
    choice.map = if mode then mapFor(library, mode.id, choice.map) else nil
end

local function load(library: Library.Library): Choice
    local choice = usual()
    if Storage.get(SAVED) ~= nil then
        readSaved(choice)
    else
        readLastGame(choice, library)
    end
    settle(choice, library)
    return choice
end

local function save(choice: Choice)
    Storage.set(SAVED, {
        gameMode = choice.gameMode,
        map = choice.map,
        hosted = choice.hosted,
        listed = choice.listed,
        mostPlayers = choice.mostPlayers,
        voiceQuality = choice.voiceQuality,
        rating = choice.rating,
    })
end

-- Picks a mode. Gives back the map it moved to when the map you had
-- doesn't fit it, or nil.
local function pickMode(choice: Choice, library: Library.Library, modeId: string): string?
    local before = choice.map
    choice.gameMode = modeId
    choice.map = mapFor(library, modeId, before)
    save(choice)
    return if choice.map ~= before then choice.map else nil
end

local function pickMap(choice: Choice, mapId: string)
    choice.map = mapId
    save(choice)
end

-- A game played again: its mode, map, and who could play.
local function pickGame(choice: Choice, library: Library.Library, game: RecentGame)
    choice.gameMode = game.gameMode
    choice.map = game.map
    choice.hosted = game.hosted
    choice.listed = game.listed or not game.hosted
    choice.mostPlayers = game.mostPlayers or choice.mostPlayers
    settle(choice, library)
    save(choice)
end

return table.freeze({
    load = load,
    save = save,
    pickMode = pickMode,
    pickMap = pickMap,
    pickGame = pickGame,
    VOICE_QUALITIES = VOICE_QUALITIES,
    LARGEST_MOST_PLAYERS = LARGEST_MOST_PLAYERS,
})
