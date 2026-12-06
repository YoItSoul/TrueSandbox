--!strict

-- ============================================================
-- The main menu: the hint bar
-- ============================================================
-- A line along the bottom of the screen that says what each
-- button does on the screen you're on ("A Choose  B Back  LB RB
-- Pages"), while you play with a controller (client/menu.luau leaves
-- it empty for the keyboard and mouse). Each key is drawn as the player sees it, with
-- UI.keyIcon: a key cap, or the controller's own button. Your name
-- sits at its right end (top_bar.luau).
--
-- It's made once, with room for MOST_HINTS hints of up to
-- MOST_ICONS keys each, and only changes what they show.
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local MOST_HINTS = 8
local MOST_ICONS = 2
local WIDTH_SHARE = 0.66

export type HintBar = {
    show: (hints: { MenuKeys.Hint }) -> (),
}

type Slot = { row: UIPanel, words: UILabel, icons: { UIKeyIcon }, does: UILabel }

-- An icon needs an action to start with. Hidden icons keep it until
-- a hint gives them another.
local START_ACTION = "ui_accept"

local function newSlot(parent: UIPanel): Slot
    local row = UI.panel({
        parent = parent,
        layout = "row",
        gap = Layout.SMALL_GAP,
        visible = false,
    })
    local words = UI.label({ parent = row, text = "", role = "small", verticalAlign = "center", visible = false })
    local icons: { UIKeyIcon } = {}
    for _ = 1, MOST_ICONS do
        table.insert(icons, UI.keyIcon({ parent = row, action = START_ACTION, visible = false }))
    end
    local does = UI.label({ parent = row, text = "", role = "small", verticalAlign = "center" })
    return { row = row, words = words, icons = icons, does = does }
end

local function fill(slot: Slot, hint: MenuKeys.Hint)
    slot.words.text = hint.words or ""
    slot.words.visible = hint.words ~= nil
    for index, icon in slot.icons do
        local action = hint.actions[index]
        icon.visible = action ~= nil
        if action then
            icon.action = action
        end
    end
    slot.does.text = hint.does
end

local function build(): HintBar
    local hints = UI.panel({
        anchor = "bottom_left",
        offset = { x = Layout.EDGE, y = -Layout.SMALL_GAP },
        layout = "row",
        box = "none",
        gap = Layout.COLUMN_GAP,
        width = math.floor(Layout.INSIDE_WIDTH * WIDTH_SHARE),
        height = Layout.HINT_BAR_HEIGHT,
        clickThrough = true,
        level = "popup",
    })
    local slots: { Slot } = {}
    for _ = 1, MOST_HINTS do
        table.insert(slots, newSlot(hints))
    end
    local function show(shown: { MenuKeys.Hint })
        for index, slot in slots do
            local hint = shown[index]
            slot.row.visible = hint ~= nil
            if hint then
                fill(slot, hint)
            end
        end
    end

    return { show = show }
end

return table.freeze({ build = build })
