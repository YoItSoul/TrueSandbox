--!strict

-- ============================================================
-- The main menu: hosting
-- ============================================================
-- A raised card (box = "card") with what decides whether other
-- people can join the game you start:
--
--   Let others join      hosts the game on port 27020
--   Public server list   whether strangers can find it there
--   Password             what friends type to get in ("" for none)
--   Voice                how good everyone's voices sound, and how
--                        much each person talking costs every
--                        listener to download
--   Rating               the age you'd like players to be: none,
--                        13+, or 16+. Only a label on the server
--                        list; it never turns anyone away
--   Help line            where the docs explain letting friends in
--
-- The rest only matter when others can join, so they stay greyed
-- out (or hidden, like the rating and the help line) until the
-- first switch is on. Once the game
-- starts, the game itself shows the address friends type: menus
-- never get to see this computer's address. The same choices are
-- in the game's own Let others join window, for a game you're
-- already playing (the pause menu's hosting card).
-- ============================================================

local Layout = require("./layout")

local VOICE_QUALITIES: { VoiceQuality } = { "low", "standard", "high", "studio" }
local VOICE_NAMES = {
    "Low (24 kbps)",
    "Standard (64 kbps)",
    "High (128 kbps)",
    "Studio (510 kbps, stereo)",
}
local STANDARD_VOICE = 2
local VOICE = "Voice"
local PASSWORD = "Password"
local PASSWORD_HINT = "None: anyone can join"
local PASSWORD_HELP = "Friends type it when they join. Leave it empty to let anyone in."
local VOICE_HELP = "How good voices sound in your game. Higher costs everyone more download "
    .. "for each person talking."
local HOSTING_HELP = "Friends type your address to join. Once you're playing, the pause menu "
    .. "shows it. Friends over the internet: truedocs.studioblack.dev/host/ports"
local RATING = "Rating"
local RATING_NAMES = { "None", "13+", "16+" }
local RATINGS: { AgeRating | false } = { false, "13+", "16+" }
local RATING_HELP = "The age you'd like players to be, shown next to your game on the server "
    .. "list. It's a label for players and parents, and it never turns anyone away."

export type Hosting = {
    isHosted: () -> boolean,
    isListed: () -> boolean,
    password: () -> string,
    voiceQuality: () -> VoiceQuality,
    rating: () -> AgeRating?,
}

-- A label and its control side by side, the labels as wide as the
-- widest so the controls line up.
type Row = { text: string, labelWidth: number, help: string }

local function labelledRow(parent: UIPanel, row: Row): UIPanel
    local panel = UI.panel({ parent = parent, layout = "row", gap = Layout.GAP })
    UI.label({
        parent = panel,
        text = row.text,
        verticalAlign = "center",
        width = row.labelWidth,
        tooltip = row.help,
    })
    return panel
end

local function build(parent: UIParent): Hosting
    local card = UI.panel({
        parent = parent,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.RIGHT_WIDTH,
    })
    UI.label({ parent = card, text = "Hosting", role = "caption" })
    local hosted = UI.checkbox({ parent = card, text = "Let others join (port 27020)" })
    local listed = UI.checkbox({
        parent = card,
        text = "Show it on the public server list",
        checked = true,
        enabled = false,
    })
    local bodySize = UI.getTheme().sizes.bodyText
    local voiceWidth = UI.measure(VOICE, { size = bodySize })
    local passwordWidth = UI.measure(PASSWORD, { size = bodySize })
    local ratingWidth = UI.measure(RATING, { size = bodySize })
    local labelWidth = math.max(voiceWidth, passwordWidth, ratingWidth)
    local controlWidth = Layout.CARD_INSIDE - labelWidth - Layout.GAP
    local passwordRow =
        labelledRow(card, { text = PASSWORD, labelWidth = labelWidth, help = PASSWORD_HELP })
    local password = UI.textField({
        parent = passwordRow,
        placeholder = PASSWORD_HINT,
        secret = true,
        enabled = false,
        width = controlWidth,
        tooltip = PASSWORD_HELP,
    })
    local voice = UI.dropdown({
        parent = labelledRow(card, { text = VOICE, labelWidth = labelWidth, help = VOICE_HELP }),
        options = VOICE_NAMES,
        selected = STANDARD_VOICE,
        enabled = false,
        width = controlWidth,
        tooltip = VOICE_HELP,
    })
    local ratingRow =
        labelledRow(card, { text = RATING, labelWidth = labelWidth, help = RATING_HELP })
    ratingRow.visible = false
    local rating = UI.dropdown({
        parent = ratingRow,
        options = RATING_NAMES,
        width = controlWidth,
        tooltip = RATING_HELP,
    })
    local help = UI.label({
        parent = card,
        text = HOSTING_HELP,
        role = "small",
        width = Layout.CARD_INSIDE,
        visible = false,
    })
    hosted.changed:connect(function(isOn)
        listed.enabled = isOn
        password.enabled = isOn
        voice.enabled = isOn
        ratingRow.visible = isOn
        help.visible = isOn
    end)
    return {
        isHosted = function()
            return hosted.checked
        end,
        isListed = function()
            return listed.checked
        end,
        password = function()
            return password.text
        end,
        voiceQuality = function()
            return VOICE_QUALITIES[voice.selected]
        end,
        rating = function()
            local chosen = RATINGS[rating.selected]
            return if hosted.checked and chosen then chosen else nil
        end,
    }
end

return table.freeze({ build = build })
