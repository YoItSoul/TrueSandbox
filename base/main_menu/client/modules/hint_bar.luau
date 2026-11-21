--!strict

-- ============================================================
-- The main menu: the hint bar
-- ============================================================
-- A line along the bottom of the screen that always says what each
-- key does on the screen you're on ("A Choose  B Back  LB RB
-- Pages"), for the keyboard and mouse or the controller, whichever
-- you last used. Your name sits at its right end (top_bar.luau).
--
-- It's made once, with room for MOST_HINTS hints, and only changes
-- what they say.
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local MOST_HINTS = 8
local WIDTH_SHARE = 0.66

export type HintBar = {
    show: (hints: { MenuKeys.Hint }) -> (),
}

type Slot = { row: UIPanel, key: UILabel, does: UILabel }

local function newSlot(parent: UIPanel): Slot
    local row = UI.panel({
        parent = parent,
        layout = "row",
        gap = Layout.SMALL_GAP,
        visible = false,
    })
    local chip = UI.panel({ parent = row, box = "inset" })
    local key = UI.label({ parent = chip, text = "", role = "caption", verticalAlign = "center" })
    local does = UI.label({ parent = row, text = "", role = "small", verticalAlign = "center" })
    return { row = row, key = key, does = does }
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
            slot.key.text = if hint then hint.key else ""
            slot.does.text = if hint then hint.does else ""
        end
    end

    return { show = show }
end

return table.freeze({ build = build })
