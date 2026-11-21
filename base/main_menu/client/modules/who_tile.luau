--!strict

-- ============================================================
-- The main menu: who can play
-- ============================================================
-- One simple choice: Just me, or Let others join. Letting others
-- join hosts the game on port 27020 when you press Play, so having
-- friends over is still one press and Play.
--
-- A game mode that can fill its empty places with bots
-- (fills_with_bots in its mod.toml) gets one more choice:
--
--   Fill the game with bots      on to start with for Just me, since
--                                a mode like Traitor can't start a
--                                round alone
--   How many                     how many players they fill it to:
--                                "You and 7 bots" for Just me, "8
--                                players" when others can join
--   They play on                 Easy, Normal, or Hard (how good they are)
--
-- The menu keeps it for each mode (choices.luau). A mode that can't
-- use bots shows none of it. The few things that only matter when
-- others can join show under Let others join:
--
--   Show it on the server list   whether strangers can find it
--   Most players                 how many can be in it at once
--   Password                     what friends type ("" for none)
--   More: bots, voice and rating bots (off to start with, and they
--                                leave as people join), how good
--                                voices sound, and the age you'd
--                                like players to be (only a label
--                                on the server list: it never turns
--                                anyone away)
--
-- Bots go under More when others can join, so Play stays in sight
-- under the tiles.
--
-- Once the game starts, the game itself shows the address friends
-- type: menus never see this computer's address. The same choices
-- are in the game's own Let others join window, for a game you're
-- already playing (the pause menu's hosting card).
-- ============================================================

local Choices = require("./choices")
local Layout = require("./layout")
local Library = require("./library")

local MOST_PLAYERS: { number } = { 2, 4, 6, 8, 10, 12, 16, 24, 32, 48, 64 }
local VOICE_NAMES = {
    "Low (24 kbps)",
    "Standard (64 kbps)",
    "High (128 kbps)",
    "Studio (510 kbps, stereo)",
}
local RATING_NAMES = { "None", "13+", "16+" }
local RATINGS: { AgeRating | false } = { false, "13+", "16+" }
local ALONE_NOTE = "Only you play. Pick Let others join to play with friends."
local BOTS_ALONE_NOTE = "You'll play with bots. Pick Let others join to play with friends."
local BOT_SKILL_NAMES = { "Easy", "Normal", "Hard" }
local BOTS_SWITCH = "Fill the game with bots"
local BOTS_HELP = "Bots take any spots nobody's in, so the game can start. They only know what "
    .. "a player in their spot would."
local BOTS_LEAVE_NOTE = "They'll leave as people join."
local COUNT_LABEL = "How many"
local COUNT_HELP = "How many players the bots fill the game up to, you included."
local SKILL_LABEL = "They play on"
local SKILL_HELP = "Pick how hard the bots are to beat."
local MORE_TITLE = "More: voice and rating"
local MORE_WITH_BOTS_TITLE = "More: bots, voice and rating"
local HOSTING_NOTE = "Friends join with your address, which shows once you're playing. "
    .. "It uses port 27020."
local PORTS_HELP = "Hosts your game when you press Play. Friends over the internet: "
    .. "truedocs.studioblack.dev/host/ports"
local PASSWORD_HELP = "Friends type it when they join. Leave it empty to let anyone in."
local VOICE_HELP = "How good voices sound in your game. Higher costs everyone more download "
    .. "for each person talking."
local RATING_HELP = "The age you'd like players to be, shown next to your game on the server "
    .. "list. It's a label for players and parents, and it never turns anyone away."

export type WhoTile = {
    card: UIPanel,
    alone: UIButton,
    hosted: UIButton,
    show: () -> (),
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

local function labelled(parent: UIParent, text: string, help: string): UIPanel
    local row = UI.panel({
        parent = parent,
        layout = "row",
        gap = Layout.GAP,
        width = Layout.TILE_INSIDE,
    })
    UI.label({ parent = row, text = text, verticalAlign = "center", tooltip = help, grow = true })
    return row
end

local function optionNames(): { string }
    local names = {}
    for _, count in MOST_PLAYERS do
        table.insert(names, `{count} players`)
    end
    return names
end

-- The choices that only matter when others can join.
type Parts = {
    panel: UIPanel,
    listed: UICheckbox,
    most: UIDropdown,
    password: UITextField,
    controlWidth: number,
}

-- How many players the bots fill the game to, the way the player
-- counts them: "You and 7 bots" alone, "8 players" with others.
local function countNames(isHosted: boolean): { string }
    local names = {}
    for _, players in Choices.BOT_PLAYERS do
        table.insert(names, if isHosted then `{players} players` else `You and {players - 1} bots`)
    end
    return names
end

-- Bots, for a mode that can use them: once for Just me, and once
-- under More for Let others join, with a line saying they leave.
type BotParts = {
    panel: UIPanel,
    fill: UICheckbox,
    countRow: UIPanel,
    count: UIDropdown,
    skillRow: UIPanel,
    skill: UIDropdown,
}

local function buildBotParts(
    parent: UIParent,
    choice: Choices.Choice,
    controlWidth: number,
    changed: () -> (),
    isHosted: boolean
): BotParts
    local panel = UI.panel({ parent = parent, gap = Layout.SMALL_GAP })
    local fill = UI.checkbox({
        parent = panel,
        text = BOTS_SWITCH,
        tooltip = BOTS_HELP,
    })
    local countRow = labelled(panel, COUNT_LABEL, COUNT_HELP)
    -- "You and 11 bots" needs more room than "12 players", which lines
    -- up with the other hosting choices.
    local count = UI.dropdown({
        parent = countRow,
        options = countNames(isHosted),
        selected = nearestIndex(Choices.BOT_PLAYERS, Choices.botPlayers(choice)),
        width = if isHosted then controlWidth else math.floor(Layout.TILE_INSIDE * 0.62),
        tooltip = COUNT_HELP,
    })
    local skillRow = labelled(panel, SKILL_LABEL, SKILL_HELP)
    local skill = UI.dropdown({
        parent = skillRow,
        options = BOT_SKILL_NAMES,
        selected = 2,
        width = math.floor(controlWidth * 0.66),
        tooltip = SKILL_HELP,
    })
    if isHosted then
        UI.label({
            parent = panel,
            text = BOTS_LEAVE_NOTE,
            role = "small",
            width = Layout.TILE_INSIDE,
        })
    end
    fill.changed:connect(function(isOn)
        Choices.setBots(choice, isOn)
        changed()
    end)
    count.changed:connect(function(index)
        Choices.setBotPlayers(choice, Choices.BOT_PLAYERS[index])
        changed()
    end)
    skill.changed:connect(function(index)
        Choices.setBotSkill(choice, Choices.BOT_SKILLS[index])
        changed()
    end)
    return {
        panel = panel,
        fill = fill,
        countRow = countRow,
        count = count,
        skillRow = skillRow,
        skill = skill,
    }
end

local function buildHostingParts(parent: UIParent, choice: Choices.Choice, changed: () -> ()): Parts
    local parts = UI.panel({ parent = parent, gap = Layout.SMALL_GAP })
    local listed = UI.checkbox({
        parent = parts,
        text = "Show it on the server list",
        checked = choice.listed,
    })
    listed.changed:connect(function(isOn)
        choice.listed = isOn
        changed()
    end)
    local controlWidth = math.floor(Layout.TILE_INSIDE * 0.55)
    local most = UI.dropdown({
        parent = labelled(parts, "Most players", "How many people can be in your game at once."),
        options = optionNames(),
        selected = nearestIndex(MOST_PLAYERS, choice.mostPlayers),
        width = controlWidth,
    })
    most.changed:connect(function(index)
        choice.mostPlayers = MOST_PLAYERS[index]
        changed()
    end)
    local password = UI.textField({
        parent = labelled(parts, "Password", PASSWORD_HELP),
        placeholder = "None",
        secret = true,
        width = controlWidth,
        tooltip = PASSWORD_HELP,
    })
    return {
        panel = parts,
        listed = listed,
        most = most,
        password = password,
        controlWidth = controlWidth,
    }
end

local function buildVoiceAndRating(
    more: UISection,
    choice: Choices.Choice,
    controlWidth: number,
    changed: () -> ()
)
    local voice = UI.dropdown({
        parent = labelled(more, "Voice", VOICE_HELP),
        options = VOICE_NAMES,
        selected = table.find(Choices.VOICE_QUALITIES, choice.voiceQuality) or 2,
        width = controlWidth,
        tooltip = VOICE_HELP,
    })
    voice.changed:connect(function(index)
        choice.voiceQuality = Choices.VOICE_QUALITIES[index]
        changed()
    end)
    local rating = UI.dropdown({
        parent = labelled(more, "Rating", RATING_HELP),
        options = RATING_NAMES,
        selected = if choice.rating == "13+" then 2 elseif choice.rating == "16+" then 3 else 1,
        width = controlWidth,
        tooltip = RATING_HELP,
    })
    rating.changed:connect(function(index)
        local picked = RATINGS[index]
        choice.rating = if picked then picked else nil
        changed()
    end)
end

local function build(
    parent: UIParent,
    choice: Choices.Choice,
    library: Library.Library,
    changed: () -> ()
): WhoTile
    local card = UI.panel({
        parent = parent,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.TILE_WIDTH,
        height = Layout.TILE_CARD_HEIGHT,
    })
    UI.label({
        parent = card,
        text = "Who can play",
        role = "caption",
        color = UI.getTheme().colors.muted,
    })
    local alone = UI.button({
        parent = card,
        text = "Just me",
        look = "quiet",
        width = Layout.TILE_INSIDE,
    })
    local hosted = UI.button({
        parent = card,
        text = "Let others join",
        look = "quiet",
        width = Layout.TILE_INSIDE,
        tooltip = PORTS_HELP,
    })
    local note = UI.label({ parent = card, text = "", role = "small", width = Layout.TILE_INSIDE })
    local aloneWidth = math.floor(Layout.TILE_INSIDE * 0.55)
    local aloneBots = buildBotParts(card, choice, aloneWidth, changed, false)
    local parts = buildHostingParts(card, choice, changed)
    local more = UI.section({ parent = parts.panel, title = MORE_TITLE, expanded = false })
    local hostedBots = buildBotParts(more, choice, parts.controlWidth, changed, true)
    buildVoiceAndRating(more, choice, parts.controlWidth, changed)

    local function showBots(bots: BotParts, isShown: boolean, isOn: boolean)
        bots.panel.visible = isShown
        bots.fill.checked = isOn
        bots.countRow.visible = isOn
        bots.skillRow.visible = isOn
        bots.count.selected = nearestIndex(Choices.BOT_PLAYERS, Choices.botPlayers(choice))
        bots.skill.selected = table.find(Choices.BOT_SKILLS, Choices.botSkill(choice)) or 2
    end

    -- Shows the choice as it is now, like after Play again or a new
    -- mode picked one.
    local function show()
        local hasBots = Choices.chosenBots(choice, library) ~= nil
        alone.selected = not choice.hosted
        hosted.selected = choice.hosted
        parts.panel.visible = choice.hosted
        parts.listed.checked = choice.listed
        parts.most.selected = nearestIndex(MOST_PLAYERS, choice.mostPlayers)
        note.text = if choice.hosted
            then HOSTING_NOTE
            elseif hasBots then BOTS_ALONE_NOTE
            else ALONE_NOTE
        local canUse = Choices.canUseBots(choice, library)
        showBots(aloneBots, canUse and not choice.hosted, hasBots)
        showBots(hostedBots, canUse, hasBots)
        more.title = if canUse then MORE_WITH_BOTS_TITLE else MORE_TITLE
    end
    local function pick(isHosted: boolean)
        choice.hosted = isHosted
        show()
        changed()
    end
    aloneBots.fill.changed:connect(show)
    hostedBots.fill.changed:connect(show)
    alone.pressed:connect(function()
        pick(false)
    end)
    hosted.pressed:connect(function()
        pick(true)
    end)
    show()

    return {
        card = card,
        alone = alone,
        hosted = hosted,
        show = show,
        password = function()
            return parts.password.text
        end,
    }
end

return table.freeze({ build = build })
