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
-- A mode with settings of its own ([[setting]] in its mod.toml, like
-- Traitor's round length) keeps what you picked for each, by mode.
-- Only values the mode still allows go to Session.start; the rest
-- fall back to its default.
--
-- A mode and a map always fit each other here: picking a mode the
-- map doesn't fit moves to a map it plays on, and says so.
--
-- Most players follows the picked map's own "up to" until you pick
-- a number yourself, or play a recent game again with its own
-- number; from then on it stays that number.
-- ============================================================

local Library = require("./library")

local SAVED = "nextGame"
local FIRST_MODE = "sandbox"
local USUAL_MAX_PLAYERS = 8
local LARGEST_MAX_PLAYERS = 64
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
    maxPlayers: number,
    maxPlayersPicked: boolean,
    voiceQuality: VoiceQuality,
    rating: AgeRating?,
    bots: { [string]: BotChoice },
    settings: { [string]: { [string]: ModeSettingValue } },
}

local function usual(): Choice
    return {
        gameMode = nil,
        map = nil,
        hosted = false,
        listed = true,
        maxPlayers = USUAL_MAX_PLAYERS,
        maxPlayersPicked = false,
        voiceQuality = "standard",
        rating = nil,
        bots = {},
        settings = {},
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

-- A words setting's list: at most MOST_WORDS words, each at most
-- WORD_LETTERS letters, the way Session.start takes it.
local MOST_WORDS = 32
local WORD_LETTERS = 64

local function isWords(value: any): boolean
    if type(value) ~= "table" or #value > MOST_WORDS then
        return false
    end
    for _, word in value do
        if type(word) ~= "string" or word == "" or utf8.len(word) == nil or (utf8.len(word) :: number) > WORD_LETTERS then
            return false
        end
    end
    return true
end

-- Words typed with commas between them, each trimmed, the empty ones
-- left out, cut to MOST_WORDS words of WORD_LETTERS letters.
local function wordsFrom(text: string): { string }
    local words: { string } = {}
    for piece in string.gmatch(text, "[^,]+") do
        local word = string.match(piece, "^%s*(.-)%s*$") or ""
        if utf8.len(word) == nil then
            continue
        end
        if (utf8.len(word) :: number) > WORD_LETTERS then
            word = string.sub(word, 1, (utf8.offset(word, WORD_LETTERS + 1) :: number) - 1)
        end
        if word ~= "" and #words < MOST_WORDS then
            table.insert(words, word)
        end
    end
    return words
end

-- What was kept for each mode's settings: names and plain values,
-- and lists of words. Whether the mode still allows them is checked
-- when they're used.
local function readKept(entry: { [any]: any }): { [string]: ModeSettingValue }
    local kept: { [string]: ModeSettingValue } = {}
    for name, value in entry do
        local kind = type(value)
        local isPlain = kind == "number" or kind == "boolean" or kind == "string"
        if type(name) == "string" and (isPlain or isWords(value)) then
            kept[name] = value
        end
    end
    return kept
end

local function readSettings(saved: any): { [string]: { [string]: ModeSettingValue } }
    local settings: { [string]: { [string]: ModeSettingValue } } = {}
    if type(saved) ~= "table" then
        return settings
    end
    for modeId, entry in saved do
        if type(modeId) == "string" and type(entry) == "table" then
            settings[modeId] = readKept(entry)
        end
    end
    return settings
end

-- A game played again brings back the settings it was played with.
local function rememberPlayedSettings(choice: Choice, game: RecentGame)
    local played = game.settings
    if not played then
        return
    end
    local kept: { [string]: ModeSettingValue } = {}
    for name, value in played do
        kept[name] = value
    end
    choice.settings[game.gameMode] = kept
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
    if type(saved.maxPlayers) == "number" then
        choice.maxPlayers = math.clamp(math.floor(saved.maxPlayers), 2, LARGEST_MAX_PLAYERS)
    end
    -- Saved before Most players followed the map: a number other
    -- than the old usual one was picked.
    choice.maxPlayersPicked = if type(saved.maxPlayersPicked) == "boolean"
        then saved.maxPlayersPicked
        else choice.maxPlayers ~= USUAL_MAX_PLAYERS
    if table.find(VOICE_QUALITIES, saved.voiceQuality) then
        choice.voiceQuality = saved.voiceQuality
    end
    choice.rating = if saved.rating == "13+" or saved.rating == "16+" then saved.rating else nil
    choice.bots = readBots(saved.bots)
    choice.settings = readSettings(saved.settings)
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
    choice.maxPlayers = last.maxPlayers or USUAL_MAX_PLAYERS
    -- A game played before keeps the Most players it was played with.
    choice.maxPlayersPicked = last.maxPlayers ~= nil
    rememberPlayedBots(choice, last)
    rememberPlayedSettings(choice, last)
end

-- Most players as the picked map says, unless you picked it.
local function followMap(choice: Choice, library: Library.Library)
    if choice.maxPlayersPicked then
        return
    end
    local map = if choice.map then library.map(choice.map) else nil
    local most = if map and map.players then map.players.max else USUAL_MAX_PLAYERS
    choice.maxPlayers = math.clamp(math.floor(most), 2, LARGEST_MAX_PLAYERS)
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
    followMap(choice, library)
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
        maxPlayers = choice.maxPlayers,
        maxPlayersPicked = choice.maxPlayersPicked,
        voiceQuality = choice.voiceQuality,
        rating = choice.rating,
        bots = choice.bots,
        settings = choice.settings,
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

-- Whether a mode's setting allows a value, the way Session.start
-- checks it: a number in its range and on its step, true or false
-- for a switch, one of a choice's choices, a list of words for words.
local STEP_SLACK = 1e-6

local function allows(setting: ModeSetting, value: ModeSettingValue?): boolean
    if setting.kind == "switch" then
        return type(value) == "boolean"
    elseif setting.kind == "choice" then
        return type(value) == "string" and table.find(setting.choices or {}, value) ~= nil
    elseif setting.kind == "words" then
        return isWords(value)
    end
    local least, most, step = setting.min or 0, setting.max or 0, setting.step or 0
    if type(value) ~= "number" or value < least or value > most then
        return false
    end
    local steps = if step > 0 then (value - least) / step else 0
    return math.abs(steps - math.round(steps)) < STEP_SLACK
end

-- The picked mode's settings, or none.
local function modeSettings(choice: Choice, library: Library.Library): { ModeSetting }
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    return if mode then mode.settings else {}
end

-- What a setting of the picked mode is now: what you picked, while
-- the mode still allows it, or its default.
local function settingValue(choice: Choice, setting: ModeSetting): ModeSettingValue
    local kept = if choice.gameMode then choice.settings[choice.gameMode] else nil
    local value = if kept then kept[setting.name] else nil
    return if value ~= nil and allows(setting, value) then value else setting.default
end

local function setSetting(choice: Choice, name: string, value: ModeSettingValue)
    local modeId = choice.gameMode
    if not modeId then
        return
    end
    local kept = choice.settings[modeId] or {}
    kept[name] = value
    choice.settings[modeId] = kept
    save(choice)
end

-- The settings Play asks for (Session.start's settings): every one
-- of the picked mode's, or nil when it has none.
local function chosenSettings(choice: Choice, library: Library.Library): { [string]: ModeSettingValue }?
    local settings = modeSettings(choice, library)
    if #settings == 0 then
        return nil
    end
    local chosen: { [string]: ModeSettingValue } = {}
    for _, setting in settings do
        chosen[setting.name] = settingValue(choice, setting)
    end
    return chosen
end

-- Picks a mode. Gives back the map it moved to when the map you had
-- doesn't fit it, or nil.
local function pickMode(choice: Choice, library: Library.Library, modeId: string): string?
    local before = choice.map
    choice.gameMode = modeId
    choice.map = mapFor(library, modeId, before)
    followMap(choice, library)
    save(choice)
    return if choice.map ~= before then choice.map else nil
end

local function pickMap(choice: Choice, library: Library.Library, mapId: string)
    choice.map = mapId
    followMap(choice, library)
    save(choice)
end

local function pickMaxPlayers(choice: Choice, count: number)
    choice.maxPlayers = count
    choice.maxPlayersPicked = true
    save(choice)
end

-- A game played again: its mode, map, who could play, its bots, and
-- its settings.
local function pickGame(choice: Choice, library: Library.Library, game: RecentGame)
    choice.gameMode = game.gameMode
    choice.map = game.map
    choice.hosted = game.hosted
    choice.listed = game.listed or not game.hosted
    if game.maxPlayers then
        choice.maxPlayers = game.maxPlayers
        choice.maxPlayersPicked = true
    end
    rememberPlayedBots(choice, game)
    rememberPlayedSettings(choice, game)
    settle(choice, library)
    save(choice)
end

return table.freeze({
    load = load,
    save = save,
    pickMode = pickMode,
    pickMap = pickMap,
    pickMaxPlayers = pickMaxPlayers,
    pickGame = pickGame,
    canUseBots = canUseBots,
    chosenBots = chosenBots,
    botSkill = botSkill,
    botPlayers = botPlayers,
    setBots = setBots,
    setBotSkill = setBotSkill,
    setBotPlayers = setBotPlayers,
    modeSettings = modeSettings,
    settingValue = settingValue,
    setSetting = setSetting,
    chosenSettings = chosenSettings,
    wordsFrom = wordsFrom,
    VOICE_QUALITIES = VOICE_QUALITIES,
    BOT_SKILLS = BOT_SKILLS,
    BOT_PLAYERS = BOT_PLAYERS,
    LARGEST_MAX_PLAYERS = LARGEST_MAX_PLAYERS,
})
