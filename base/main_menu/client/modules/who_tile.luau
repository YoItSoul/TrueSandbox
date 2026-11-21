--!strict

-- ============================================================
-- The main menu: who can play
-- ============================================================
-- One simple choice: Just me, or Let others join. Letting others
-- join hosts the game on port 27020 when you press Play, so having
-- friends over is still one press and Play. The few things that
-- only matter then show under it:
--
--   Show it on the server list   whether strangers can find it
--   Most players                 how many can be in it at once
--   Password                     what friends type ("" for none)
--   More: voice and rating       how good voices sound, and the
--                                age you'd like players to be
--                                (only a label on the server list:
--                                it never turns anyone away)
--
-- Once the game starts, the game itself shows the address friends
-- type: menus never see this computer's address. The same choices
-- are in the game's own Let others join window, for a game you're
-- already playing (the pause menu's hosting card).
-- ============================================================

local Choices = require("./choices")
local Layout = require("./layout")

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

local function buildMore(
    parent: UIParent,
    choice: Choices.Choice,
    controlWidth: number,
    changed: () -> ()
)
    local more = UI.section({ parent = parent, title = "More: voice and rating", expanded = false })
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

local function build(parent: UIParent, choice: Choices.Choice, changed: () -> ()): WhoTile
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
    local parts = buildHostingParts(card, choice, changed)
    buildMore(parts.panel, choice, parts.controlWidth, changed)

    -- Shows the choice as it is now, like after Play again picked one.
    local function show()
        alone.selected = not choice.hosted
        hosted.selected = choice.hosted
        parts.panel.visible = choice.hosted
        parts.listed.checked = choice.listed
        parts.most.selected = nearestIndex(MOST_PLAYERS, choice.mostPlayers)
        note.text = if choice.hosted then HOSTING_NOTE else ALONE_NOTE
    end
    local function pick(isHosted: boolean)
        choice.hosted = isHosted
        show()
        changed()
    end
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
