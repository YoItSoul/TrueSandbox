--!strict

-- ============================================================
-- The main menu: Play
-- ============================================================
-- The page the menu opens on is the game you'll play next:
--
--   Your next game
--   Sandbox on Training Yard, just you.
--   [Game mode]  [Map]  [Who can play]
--   > Traitor's settings
--   [                 Play                 ]       Play again
--
-- The sentence says what Play will do, bots too ("Traitor on
-- Foundry, just you and 7 bots."). The tiles are filled in
-- from last time (choices.luau), so most nights it's one press.
-- When the text is big and the screen holds less (Layout.IS_SHORT),
-- Play sits beside the sentence, so it's always in sight.
-- A mode with settings of its own lists them under the tiles,
-- folded away to start with (mode_settings.luau).
-- Pressing a tile opens the picker; with five choices or fewer,
-- its arrows step through them in place. If the game can't start
-- that way, the reason shows in red under Play.
-- ============================================================

local Choices = require("./choices")
local ChoiceTile = require("./choice_tile")
local Layout = require("./layout")
local Library = require("./library")
local ModeSettings = require("./mode_settings")
local PlayAgain = require("./play_again")
local Picture = require("./picture")
local WhoTile = require("./who_tile")
local Words = require("./words")

export type Handlers = {
    openModes: () -> (),
    openMaps: () -> (),
    stepMode: (by: number) -> (),
    stepMap: (by: number) -> (),
    hostingChanged: () -> (),
    play: () -> (),
    playAgain: PlayAgain.Handlers,
}

export type Home = {
    page: UIPanel,
    play: UIButton,
    modeTile: ChoiceTile.Tile,
    mapTile: ChoiceTile.Tile,
    who: WhoTile.WhoTile,
    settings: ModeSettings.ModeSettings,
    playAgain: PlayAgain.PlayAgain,
    refresh: () -> (),
    note: (text: string) -> (),
    problem: (text: string?) -> (),
}

local function whoWords(choice: Choices.Choice, library: Library.Library): string
    local bots = Choices.chosenBots(choice, library)
    if choice.hosted then
        return if bots then "with bots until others join" else "and others can join"
    end
    local players = if bots then bots.players else nil
    if not players then
        return if bots then "just you and some bots" else "just you"
    end
    return `just you and {Words.count(players - 1, "bot", "bots")}`
end

local function sentenceOf(choice: Choices.Choice, library: Library.Library): string
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    local map = if choice.map then library.map(choice.map) else nil
    if not mode then
        return "No game modes are installed."
    elseif not map then
        return `{library.modeName(mode)} has no map to play on.`
    end
    return `{library.modeName(mode)} on {map.name}, {whoWords(choice, library)}.`
end

local function modeShown(choice: Choices.Choice, library: Library.Library): ChoiceTile.Shown
    local modes = library.modes
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    local look: Picture.Look = {
        picture = if mode then mode.picture else nil,
        name = if mode then mode.name else "?",
        isMode = true,
    }
    return {
        name = if mode then library.modeName(mode) else "None installed",
        about = if mode then mode.description else "",
        look = look,
        change = `Change mode · {Words.count(#modes, "mode", "modes")}`,
        position = if mode then table.find(modes, mode) or 1 else 1,
        count = #modes,
    }
end

local function mapShown(choice: Choices.Choice, library: Library.Library): ChoiceTile.Shown
    local fitting = if choice.gameMode then library.fittingMaps(choice.gameMode) else {}
    local map = if choice.map then library.map(choice.map) else nil
    local position = 1
    for index, candidate in fitting do
        position = if map and candidate.id == map.id then index else position
    end
    return {
        name = if map then map.name else "No map",
        about = if map then map.description else "This mode has no map to play on.",
        look = {
            picture = if map then map.picture else nil,
            sky = if map then map.sky else nil,
            name = if map then map.name else "?",
        },
        change = `Change map · {Words.count(#library.maps, "map", "maps")}`,
        position = position,
        count = #fitting,
    }
end

local function buildSentence(parent: UIParent): (UILabel, UILabel)
    local top = UI.panel({ parent = parent, gap = Layout.TINY_GAP, grow = Layout.IS_SHORT })
    UI.label({
        parent = top,
        text = "Your next game",
        role = "caption",
        color = UI.getTheme().colors.muted,
    })
    local sentenceWidth = if Layout.IS_SHORT
        then Layout.TILES_WIDTH - Layout.SIDE_PLAY_WIDTH - Layout.COLUMN_GAP
        else Layout.TILES_WIDTH
    local sentence = UI.label({ parent = top, text = "", role = "title", width = sentenceWidth })
    local note = UI.label({
        parent = top,
        text = "",
        role = "small",
        color = UI.getTheme().colors.accent,
        width = Layout.TILES_WIDTH,
        visible = false,
    })
    return sentence, note
end

local function build(
    parent: UIParent,
    choice: Choices.Choice,
    library: Library.Library,
    handlers: Handlers
): Home
    local page = UI.panel({
        parent = parent,
        layout = if Layout.IS_PLAY_AGAIN_BESIDE then "row" else "column",
        gap = Layout.BIG_GAP,
    })
    local left = UI.panel({ parent = page, gap = Layout.COLUMN_GAP, width = Layout.TILES_WIDTH })
    local heading = if Layout.IS_SHORT
        then UI.panel({
            parent = left,
            layout = "row",
            gap = Layout.COLUMN_GAP,
            width = Layout.TILES_WIDTH,
        })
        else left
    local sentence, note = buildSentence(heading)
    local tiles = UI.panel({
        parent = left,
        layout = "grid",
        columns = Layout.TILE_COLUMNS,
        gap = Layout.TILES_GAP,
    })
    local modeTile = ChoiceTile.build(tiles, "Game mode", {
        open = handlers.openModes,
        step = handlers.stepMode,
    })
    local mapTile = ChoiceTile.build(tiles, "Map", {
        open = handlers.openMaps,
        step = handlers.stepMap,
    })
    local who = WhoTile.build(tiles, choice, library, function()
        sentence.text = sentenceOf(choice, library)
        handlers.hostingChanged()
    end)
    local settings = ModeSettings.build(left, choice, library)
    local play = UI.button({
        parent = heading,
        text = "Play",
        style = "primary",
        align = "center",
        width = if Layout.IS_SHORT then Layout.SIDE_PLAY_WIDTH else Layout.TILES_WIDTH,
    })
    local problem = UI.label({
        parent = left,
        text = "",
        role = "small",
        color = UI.getTheme().colors.red,
        width = Layout.TILES_WIDTH,
        visible = false,
    })
    play.pressed:connect(handlers.play)
    local playAgain = PlayAgain.build(page, library, handlers.playAgain)

    local function refresh()
        sentence.text = sentenceOf(choice, library)
        modeTile.show(modeShown(choice, library))
        mapTile.show(mapShown(choice, library))
        who.show()
        settings.show()
        play.enabled = choice.gameMode ~= nil and choice.map ~= nil
    end
    refresh()

    return {
        page = page,
        play = play,
        modeTile = modeTile,
        mapTile = mapTile,
        who = who,
        settings = settings,
        playAgain = playAgain,
        refresh = refresh,
        note = function(text)
            note.text = text
            note.visible = text ~= ""
        end,
        problem = function(text)
            problem.text = text or ""
            problem.visible = text ~= nil
        end,
    }
end

return table.freeze({ build = build })
