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
-- For a mode that can fill its empty places with bots
-- (fillsWithBots), whether it does is kept for that mode, once for
-- Just me and once for Let others join, with how many players they
-- fill it to and how well they play.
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
local BOT_SKILLS: { BotSkill } = { "easy", "normal", "hard" }
-- How many players bots can fill a game to, you included. 8 makes a
-- lively round of Traitor: two traitors and an inspector.
local BOT_PLAYERS: { number } = { 4, 6, 8, 12, 16 }
local USUAL_BOT_PLAYERS = 8

-- Bots for one game mode. With Just me they're on to start with,
-- since a mode like Traitor can't start a round alone. With Let
-- others join they're the host's choice, off to start with.
export type BotChoice = {
    alone: boolean,
    hosted: boolean,
    skill: BotSkill,
    players: number,
}

export type Choice = {
    gameMode: string?,
    map: string?,
    hosted: boolean,
    listed: boolean,
    mostPlayers: number,
    voiceQuality: VoiceQuality,
    rating: AgeRating?,
    bots: { [string]: BotChoice },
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
        bots = {},
    }
end

local function usualBots(): BotChoice
    return { alone = true, hosted = false, skill = "normal", players = USUAL_BOT_PLAYERS }
end

-- The bots kept for a mode, or the usual ones when nothing is.
local function botsFor(choice: Choice, modeId: string): BotChoice
    return choice.bots[modeId] or usualBots()
end

-- The bots kept for a mode, made and kept when there are none yet.
local function ownBots(choice: Choice, modeId: string): BotChoice
    local bots = choice.bots[modeId] or usualBots()
    choice.bots[modeId] = bots
    return bots
end

local function readBots(saved: any): { [string]: BotChoice }
    local bots: { [string]: BotChoice } = {}
    if type(saved) ~= "table" then
        return bots
    end
    for modeId, entry in saved do
        if type(modeId) == "string" and type(entry) == "table" then
            bots[modeId] = {
                alone = entry.alone ~= false,
                hosted = entry.hosted == true,
                skill = if table.find(BOT_SKILLS, entry.skill) then entry.skill else "normal",
                players = if table.find(BOT_PLAYERS, entry.players)
                    then entry.players
                    else USUAL_BOT_PLAYERS,
            }
        end
    end
    return bots
end

-- A game played with bots turns them on for its mode, that way.
local function rememberPlayedBots(choice: Choice, game: RecentGame)
    local played = game.bots
    if not played then
        return
    end
    local bots = ownBots(choice, game.gameMode)
    if game.hosted then
        bots.hosted = true
    else
        bots.alone = true
    end
    bots.skill = played.skill
    if played.players and table.find(BOT_PLAYERS, played.players) then
        bots.players = played.players
    end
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
    choice.bots = readBots(saved.bots)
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
    rememberPlayedBots(choice, last)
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
        bots = choice.bots,
    })
end

-- Whether the picked mode can fill its empty places with bots.
local function canUseBots(choice: Choice, library: Library.Library): boolean
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    return mode ~= nil and mode.fillsWithBots
end

-- The bots Play asks for (Session.start's bots), or nil for none.
local function chosenBots(choice: Choice, library: Library.Library): BotFill?
    local modeId = choice.gameMode
    if not modeId or not canUseBots(choice, library) then
        return nil
    end
    local bots = botsFor(choice, modeId)
    local isOn = if choice.hosted then bots.hosted else bots.alone
    return if isOn then { skill = bots.skill, players = bots.players } else nil
end

-- The skill kept for the picked mode's bots.
local function botSkill(choice: Choice): BotSkill
    return if choice.gameMode then botsFor(choice, choice.gameMode).skill else "normal"
end

-- How many players the picked mode's bots fill the game to.
local function botPlayers(choice: Choice): number
    return if choice.gameMode then botsFor(choice, choice.gameMode).players else USUAL_BOT_PLAYERS
end

-- Turns bots on or off for the picked mode and who can play.
local function setBots(choice: Choice, isOn: boolean)
    local modeId = choice.gameMode
    if not modeId then
        return
    end
    local bots = ownBots(choice, modeId)
    if choice.hosted then
        bots.hosted = isOn
    else
        bots.alone = isOn
    end
    save(choice)
end

local function setBotSkill(choice: Choice, skill: BotSkill)
    if choice.gameMode then
        ownBots(choice, choice.gameMode).skill = skill
        save(choice)
    end
end

local function setBotPlayers(choice: Choice, players: number)
    if choice.gameMode then
        ownBots(choice, choice.gameMode).players = players
        save(choice)
    end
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

-- A game played again: its mode, map, who could play, and its bots.
local function pickGame(choice: Choice, library: Library.Library, game: RecentGame)
    choice.gameMode = game.gameMode
    choice.map = game.map
    choice.hosted = game.hosted
    choice.listed = game.listed or not game.hosted
    choice.mostPlayers = game.mostPlayers or choice.mostPlayers
    rememberPlayedBots(choice, game)
    settle(choice, library)
    save(choice)
end

return table.freeze({
    load = load,
    save = save,
    pickMode = pickMode,
    pickMap = pickMap,
    pickGame = pickGame,
    canUseBots = canUseBots,
    chosenBots = chosenBots,
    botSkill = botSkill,
    botPlayers = botPlayers,
    setBots = setBots,
    setBotSkill = setBotSkill,
    setBotPlayers = setBotPlayers,
    VOICE_QUALITIES = VOICE_QUALITIES,
    BOT_SKILLS = BOT_SKILLS,
    BOT_PLAYERS = BOT_PLAYERS,
    LARGEST_MOST_PLAYERS = LARGEST_MOST_PLAYERS,
})
