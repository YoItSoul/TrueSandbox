--!strict

-- ============================================================
-- The main menu: the game you'll play
-- ============================================================
-- The right column of Play: the picked map's picture, the mode and
-- map's names, two lines about the map and who made it, then the
-- choices, PLAY, and your name.
--
--   WHO CAN PLAY
--   Players        [Just me] [Let others join]
--   Most players   16 players            (only when others can join;
--                                         the map's "up to" until you
--                                         pick one)
--   Public list    [On] [Off]
--   Password       none
--   Voice          Standard
--   Rating         None
--   BOTS                                 (a mode that fills with bots)
--   Fill with bots [On] [Off]
--   How many       You and 7 bots
--   They play on   [Easy] [Normal] [Hard]
--   TRAITOR                              (the mode's own settings)
--   Round minutes  [=====o----]   8
--
-- Letting others join hosts the game on UDP ports 27020 and 27021 when you press
-- Play, so having friends over is still one press and Play. Bots are
-- on to start with for Just me (a mode like Traitor can't start a
-- round alone) and off with others; the menu keeps both for each
-- mode (choices.luau). A rating is only a label on the server list:
-- it never turns anyone away. Once the game starts, the game itself
-- shows the address friends type: menus never see this computer's
-- address.
-- ============================================================

local Choices = require("./choices")
local Layout = require("./layout")
local Library = require("./library")
local OptionRows = require("./option_rows")
local Picture = require("./picture")
local PlayerName = require("./player_name")

local MAX_PLAYERS: { number } = { 2, 4, 6, 8, 10, 12, 16, 24, 32, 48, 64 }
local VOICE_NAMES = { "Low", "Standard", "High", "Studio" }
local RATING_NAMES = { "None", "13+", "16+" }
local RATINGS: { AgeRating | false } = { false, "13+", "16+" }
local SKILL_NAMES = { "Easy", "Normal", "Hard" }
local SLIDER_STEPS = 100 -- for a number setting without a step
local DESCRIPTION_LINES = 2
local MIDDLE_DOT = " · "

local PLAYERS_HELP = "Let others join hosts your game on UDP ports 27020 and 27021 when you press Play."
local PUBLIC_HELP = "Whether strangers can find your game on the server list."
local PASSWORD_HELP = "Friends type it when they join. Leave it empty to let anyone in."
local VOICE_HELP = "How good voices sound in your game. Higher costs everyone more download."
local RATING_HELP = "The age you'd like players to be, shown on the server list. It never turns anyone away."
local BOTS_HELP = "Bots take any spots nobody's in, so the game can start. They leave as people join."
local COUNT_HELP = "How many players the bots fill the game up to, you included."

export type GamePanel = {
    show: () -> (),
    problem: (text: string?) -> (),
    play: UIButton,
    first: UIButton,
    password: () -> string,
}

local function nearestIndex(list: { number }, wanted: number): number
    local best = 1
    for index, value in list do
        if math.abs(value - wanted) < math.abs(list[best] - wanted) then
            best = index
        end
    end
    return best
end

local function playerCounts(): { string }
    local names = {}
    for _, count in MAX_PLAYERS do
        table.insert(names, `{count} players`)
    end
    return names
end

-- "You and 7 bots" alone, "8 players" when others can join.
local function botCounts(isHosted: boolean): { string }
    local names = {}
    for _, players in Choices.BOT_PLAYERS do
        table.insert(names, if isHosted then `{players} players` else `You and {players - 1} bots`)
    end
    return names
end

-- ============================================================
-- 1. The picture and the words about the game
-- ============================================================

type Info = { picture: UICanvas, title: UILabel, about: UILabel, by: UILabel }

local function buildInfo(column: UIPanel): Info
    local picture = UI.canvas({
        parent = column,
        width = Layout.PICTURE_WIDTH,
        height = Layout.BIG_PICTURE_HEIGHT,
        draw = function() end,
    })
    local holder = UI.panel({ parent = column, layout = "row", gap = 0, height = Layout.INFO_HEIGHT })
    UI.panel({ parent = holder, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    local words = UI.panel({ parent = holder, gap = Layout.TINY_GAP, width = Layout.RIGHT_INSIDE })
    UI.panel({ parent = words, box = "none", width = 1, height = Layout.SMALL_GAP })
    return {
        picture = picture,
        title = UI.label({ parent = words, text = "", role = "heading", width = Layout.RIGHT_INSIDE }),
        about = UI.label({ parent = words, text = "", role = "small", width = Layout.RIGHT_INSIDE }),
        by = UI.label({ parent = words, text = "", role = "number", width = Layout.RIGHT_INSIDE }),
    }
end

local function showInfo(info: Info, choice: Choices.Choice, library: Library.Library)
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    local map = if choice.map then library.map(choice.map) else nil
    local sizes = UI.getTheme().sizes
    local names = {}
    if mode then
        table.insert(names, library.modeName(mode))
    end
    if map then
        table.insert(names, map.name)
    end
    info.title.text = UI.fit(string.upper(table.concat(names, MIDDLE_DOT)), Layout.RIGHT_INSIDE, { textSize = sizes.headingText, bold = true })
    local about = if map and map.description ~= "" then map.description elseif mode then mode.description else ""
    info.about.text = UI.fit(about, Layout.RIGHT_INSIDE, { textSize = sizes.smallText, lines = DESCRIPTION_LINES })
    local facts = {}
    if map and #map.authors > 0 then
        table.insert(facts, `by {table.concat(map.authors, ", ")}`)
    end
    if map and map.players then
        table.insert(facts, `up to {map.players.max}`)
    end
    info.by.text = UI.fit(table.concat(facts, MIDDLE_DOT), Layout.RIGHT_INSIDE, { textSize = sizes.smallText })
    local look: Picture.Look = if map
        then { picture = map.picture, sky = map.sky, name = map.name }
        else { name = "" }
    info.picture.draw = Picture.drawing(look)
end

-- ============================================================
-- 2. Who can play
-- ============================================================

type Hosting = {
    players: OptionRows.Buttons,
    rows: { UIPanel },
    most: UIDropdown,
    public: OptionRows.Buttons,
    password: UITextField,
}

local function buildHosting(parent: UIParent, choice: Choices.Choice, changed: () -> ()): Hosting
    OptionRows.heading(parent, "Who can play")
    local players = OptionRows.buttons(
        OptionRows.row(parent, "Players", PLAYERS_HELP),
        { "Just me", "Let others join" },
        if choice.hosted then 2 else 1,
        function(index)
            choice.hosted = index == 2
            changed()
        end
    )
    local mostRow = OptionRows.row(parent, "Most players")
    local most = OptionRows.dropdown(mostRow, playerCounts(), nearestIndex(MAX_PLAYERS, choice.maxPlayers), function(index)
        Choices.pickMaxPlayers(choice, MAX_PLAYERS[index])
        changed()
    end)
    local publicRow = OptionRows.row(parent, "Public list", PUBLIC_HELP)
    local public = OptionRows.buttons(publicRow, { "On", "Off" }, if choice.listed then 1 else 2, function(index)
        choice.listed = index == 1
        changed()
    end)
    local passwordRow = OptionRows.row(parent, "Password", PASSWORD_HELP)
    local password = OptionRows.textField(passwordRow, { placeholder = "none", secret = true })
    local voiceRow = OptionRows.row(parent, "Voice", VOICE_HELP)
    OptionRows.dropdown(voiceRow, VOICE_NAMES, table.find(Choices.VOICE_QUALITIES, choice.voiceQuality) or 2, function(index)
        choice.voiceQuality = Choices.VOICE_QUALITIES[index]
        changed()
    end)
    local ratingRow = OptionRows.row(parent, "Rating", RATING_HELP)
    local ratingIndex = if choice.rating == "13+" then 2 elseif choice.rating == "16+" then 3 else 1
    OptionRows.dropdown(ratingRow, RATING_NAMES, ratingIndex, function(index)
        local picked = RATINGS[index]
        choice.rating = if picked then picked else nil
        changed()
    end)
    return {
        players = players,
        rows = { mostRow, publicRow, passwordRow, voiceRow, ratingRow },
        most = most,
        public = public,
        password = password,
    }
end

-- ============================================================
-- 3. Bots, for a mode that can use them
-- ============================================================

type Bots = {
    heading: UILabel,
    switchRow: UIPanel,
    switch: OptionRows.Buttons,
    countRow: UIPanel,
    count: UIDropdown,
    skillRow: UIPanel,
    skill: OptionRows.Buttons,
}

local function buildBots(parent: UIParent, choice: Choices.Choice, changed: () -> ()): Bots
    local heading = OptionRows.heading(parent, "Bots")
    local switchRow = OptionRows.row(parent, "Fill with bots", BOTS_HELP)
    local switch = OptionRows.buttons(switchRow, { "On", "Off" }, 1, function(index)
        Choices.setBots(choice, index == 1)
        changed()
    end)
    local countRow = OptionRows.row(parent, "How many", COUNT_HELP)
    local count = OptionRows.dropdown(countRow, botCounts(false), 1, function(index)
        Choices.setBotPlayers(choice, Choices.BOT_PLAYERS[index])
        changed()
    end)
    local skillRow = OptionRows.row(parent, "They play on")
    local skill = OptionRows.buttons(skillRow, SKILL_NAMES, 2, function(index)
        Choices.setBotSkill(choice, Choices.BOT_SKILLS[index])
        changed()
    end)
    return {
        heading = heading,
        switchRow = switchRow,
        switch = switch,
        countRow = countRow,
        count = count,
        skillRow = skillRow,
        skill = skill,
    }
end

local function showBots(bots: Bots, choice: Choices.Choice, library: Library.Library)
    local canUse = Choices.canUseBots(choice, library)
    local isOn = Choices.chosenBots(choice, library) ~= nil
    bots.heading.visible = canUse
    bots.switchRow.visible = canUse
    bots.countRow.visible = canUse and isOn
    bots.skillRow.visible = canUse and isOn
    bots.switch.select(if isOn then 1 else 2)
    bots.count.options = botCounts(choice.hosted)
    bots.count.selected = nearestIndex(Choices.BOT_PLAYERS, Choices.botPlayers(choice))
    bots.skill.select(table.find(Choices.BOT_SKILLS, Choices.botSkill(choice)) or 2)
end

-- ============================================================
-- 4. The mode's own settings
-- ============================================================
-- A game mode can list settings for the host ([[setting]] in its
-- mod.toml), like Traitor's round length: a number is a slider, a
-- switch is On and Off, a choice is a dropdown, and words (like the
-- maps a mode goes round) are typed with commas between them. What
-- you pick is kept for the mode and goes to Session.start.

local function addSetting(parent: UIParent, choice: Choices.Choice, setting: ModeSetting)
    local value = Choices.settingValue(choice, setting)
    local function picked(new: ModeSettingValue)
        Choices.setSetting(choice, setting.name, new)
    end
    local line = OptionRows.row(parent, setting.text, setting.text)
    if setting.kind == "number" and type(value) == "number" then
        local least, most = setting.min or 0, setting.max or 1
        OptionRows.slider(line, value, { min = least, max = most, step = setting.step or (most - least) / SLIDER_STEPS }, picked)
    elseif setting.kind == "choice" and type(value) == "string" then
        local choices = setting.choices or {}
        OptionRows.dropdown(line, choices, table.find(choices, value) or 1, function(index)
            picked(choices[index])
        end)
    elseif setting.kind == "words" and type(value) == "table" then
        local field = OptionRows.textField(line, { placeholder = "words, with commas between", text = table.concat(value, ", ") })
        field.changed:connect(function(text)
            picked(Choices.wordsFrom(text))
        end)
    elseif type(value) == "boolean" then
        OptionRows.buttons(line, { "On", "Off" }, if value then 1 else 2, function(index)
            picked(index == 1)
        end)
    end
end

-- ============================================================
-- 5. The column
-- ============================================================

local function build(parent: UIParent, choice: Choices.Choice, library: Library.Library, changed: () -> ()): GamePanel
    local column = UI.panel({ parent = parent, gap = Layout.LINE, width = Layout.RIGHT_WIDTH })
    local info = buildInfo(column)
    local options = UI.scroll({ parent = column, width = Layout.RIGHT_WIDTH, height = Layout.OPTIONS_HEIGHT, gap = 0 })
    local show: () -> ()
    local function onChange()
        Choices.save(choice)
        show()
        changed()
    end
    local hosting = buildHosting(options, choice, onChange)
    local bots = buildBots(options, choice, onChange)
    local settings = UI.panel({ parent = options, gap = 0 })
    local problem = UI.label({ parent = options, text = "", role = "small", color = UI.getTheme().colors.red, visible = false })
    local play = UI.button({
        parent = column,
        text = "PLAY",
        style = "primary",
        role = "title",
        align = "center",
        width = Layout.RIGHT_WIDTH,
        height = Layout.PLAY_HEIGHT,
    })
    -- Nothing is right of PLAY, so Right stays on it instead of
    -- jumping up to the top bar.
    play:setFocusNext("right", play)
    PlayerName.row(column)

    local settingsFor: string? = nil
    show = function()
        showInfo(info, choice, library)
        hosting.players.select(if choice.hosted then 2 else 1)
        for _, row in hosting.rows do
            row.visible = choice.hosted
        end
        hosting.most.selected = nearestIndex(MAX_PLAYERS, choice.maxPlayers)
        hosting.public.select(if choice.listed then 1 else 2)
        showBots(bots, choice, library)
        if settingsFor ~= choice.gameMode then
            settingsFor = choice.gameMode
            settings:destroyChildren()
            local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
            local list = Choices.modeSettings(choice, library)
            if mode and #list > 0 then
                OptionRows.heading(settings, library.modeName(mode))
                for _, setting in list do
                    addSetting(settings, choice, setting)
                end
            end
        end
    end
    show()

    Layout.onRefresh(function()
        column.width = Layout.RIGHT_WIDTH
        options.width = Layout.RIGHT_WIDTH
        options.height = Layout.OPTIONS_HEIGHT
        play.width = Layout.RIGHT_WIDTH
        info.picture.width = Layout.PICTURE_WIDTH
        info.picture.height = Layout.BIG_PICTURE_HEIGHT
        for _, label in { info.title, info.about, info.by } do
            label.width = Layout.RIGHT_INSIDE
        end
        showInfo(info, choice, library)
    end)

    return {
        show = show,
        problem = function(text)
            problem.text = text or ""
            problem.visible = text ~= nil
        end,
        play = play,
        first = hosting.players.buttons[1],
        password = function()
            return hosting.password.text
        end,
    }
end

return table.freeze({ build = build })
