--!strict

-- ============================================================
-- The spawn menu: the keys line
-- ============================================================
-- Under the tiles, when no tool or tile has something to say: each
-- key drawn as the player sees it (UI.keyIcon) and what it does,
-- like "[A] to spawn  [X] to favorite  [Y] for more  [LB][RB] to
-- change tabs" on a controller. What has no key of its own, like
-- "Click", is words. It sits at the right end of the status line,
-- and is made once: showing hints only changes what it shows.
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local MOST_HINTS = 4
local MOST_ICONS = 2

-- An icon needs an action to start with. Hidden icons keep it until
-- a hint gives them another.
local START_ACTION = "ui_accept"

type Slot = { row: UIPanel, words: UILabel, icons: { UIKeyIcon }, does: UILabel }

export type KeyHints = {
    panel: UIPanel,
    show: (hints: { MenuKeys.Hint }) -> (),
}

local function label(parent: UIParent): UILabel
    return UI.label({ parent = parent, text = "", role = "small", verticalAlign = "center" })
end

local function newSlot(parent: UIPanel): Slot
    local sizes = UI.getTheme().sizes
    local row = UI.panel({ parent = parent, layout = "row", gap = sizes.gapTiny, visible = false })
    local words = label(row)
    local icons: { UIKeyIcon } = {}
    for _ = 1, MOST_ICONS do
        table.insert(icons, UI.keyIcon({ parent = row, action = START_ACTION, height = Layout.STATUS_HEIGHT, visible = false }))
    end
    return { row = row, words = words, icons = icons, does = label(row) }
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

local function build(parent: UIParent): KeyHints
    local sizes = UI.getTheme().sizes
    local panel = UI.panel({
        parent = parent,
        layout = "row",
        box = "none",
        gap = sizes.gapMedium,
        width = Layout.HINT_WIDTH,
        height = Layout.STATUS_HEIGHT,
        clickThrough = true,
    })
    -- A spacer that takes the room on the left, so the hints sit at
    -- the right end, like the words they stand in for.
    UI.panel({ parent = panel, box = "none", grow = true })
    local slots: { Slot } = {}
    for _ = 1, MOST_HINTS do
        table.insert(slots, newSlot(panel))
    end
    Layout.onRefresh(function()
        panel.width = Layout.HINT_WIDTH
        panel.height = Layout.STATUS_HEIGHT
        for _, slot in slots do
            for _, icon in slot.icons do
                icon.height = Layout.STATUS_HEIGHT
            end
        end
    end)

    local function show(hints: { MenuKeys.Hint })
        for index, slot in slots do
            local hint = hints[index]
            slot.row.visible = hint ~= nil
            if hint then
                fill(slot, hint)
            end
        end
    end

    return { panel = panel, show = show }
end

return table.freeze({ build = build })
