--!strict

-- ============================================================
-- The tool gun: the tool menu's window
-- ============================================================
-- A window in the game's soft look:
--
--   Tool gun
--   Tools: two to a line  |  the picked tool's card, in a scroll
--   the keys .................................... Done
--
-- The keys line draws each key as the player sees it (UI.keyIcon):
-- "[R] picks the next tool  ·  [E] or Done closes this".
--
-- Every tool is a quiet button (style = "quiet"), and
-- client/tool_menu.luau makes the picked one the highlight pill.
-- The settings sit in a scroll of a fixed height, so the window
-- stays the same size whichever tool is picked and the tool
-- buttons never move under the pointer. A scroll keeps room for
-- the focus ring inside each edge, and its bar takes gapMedium, so
-- a card in it is LIST_ROOM narrower than the scroll. Each tool's
-- card comes from settings_view.luau. Tools other mods define come
-- after the tool gun's own (Shared.allTools).
--
-- Each card is made the first time its tool is shown (cardFor),
-- not with the window: the cards' sliders, fields, and dropdowns
-- are most of the window, and a player looks at a few of them.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyWords = require("./key_words")
local SettingsView = require("./settings_view")

local TOOL_COLUMNS = 2
local TOOL_WIDTH = 240
local SETTINGS_WIDTH = 620
local SETTINGS_HEIGHT = 520
local SETTING_NAME_WIDTH = 220
local DONE_WIDTH = 200

export type Window = {
    panel: UIPanel,
    toolButtons: { UIButton },
    cardFor: (tool: Shared.Tool) -> SettingsView.View,
    keys: KeyLine,
    done: UIButton,
}

-- The keys line: the panel, and `refresh`, which shows the keys the
-- player has now.
export type KeyLine = {
    panel: UIPanel,
    refresh: () -> (),
}

local sizes = UI.getTheme().sizes
local LIST_ROOM = sizes.gapMedium + 2 * (sizes.focusRing + sizes.focusGap)
local BODY_WIDTH = TOOL_COLUMNS * TOOL_WIDTH
    + (TOOL_COLUMNS - 1) * sizes.gapTiny
    + sizes.gapLarge
    + SETTINGS_WIDTH

local function small(parent: UIParent, text: string): UILabel
    return UI.label({ parent = parent, text = text, role = "small", verticalAlign = "center" })
end

-- "[R] picks the next tool  ·  [E] [B] or Done closes this", with
-- the keys the player has now (key_words.luau). On a controller the
-- last icon is the button on ui_cancel, the menus' back action; on
-- a keyboard that's Escape, which opens the pause menu instead, so
-- it's left out. Without a key on reload, the first half goes.
local function buildKeyLine(parent: UIParent, width: number): KeyLine
    local panel = UI.panel({ parent = parent, layout = "row", gap = sizes.gapTiny, width = width })
    local nextIcon = UI.keyIcon({ parent = panel, action = "reload" })
    local nextWords = small(panel, "picks the next tool  ·  ")
    local useIcon = UI.keyIcon({ parent = panel, action = "use" })
    local backIcon = UI.keyIcon({ parent = panel, action = "ui_cancel" })
    local closeWords = small(panel, "")

    local function refresh()
        local words = KeyWords.current({ "use", "reload" })
        local isController = Input.lastDevice() == "controller"
        nextIcon.visible = words.reload ~= nil
        nextWords.visible = words.reload ~= nil
        useIcon.visible = words.use ~= nil
        backIcon.visible = isController
        local hasIcon = words.use ~= nil or (isController and backIcon.keyText ~= nil)
        closeWords.text = if hasIcon then "or Done closes this" else "Done closes this"
    end

    return { panel = panel, refresh = refresh }
end

local function buildToolButtons(body: UIPanel): { UIButton }
    local column = UI.panel({ parent = body, gap = sizes.gapSmall })
    UI.label({ parent = column, text = "Tools", role = "caption" })
    local grid = UI.panel({
        parent = column,
        layout = "grid",
        columns = TOOL_COLUMNS,
        gap = sizes.gapTiny,
    })
    local buttons: { UIButton } = {}
    for _, tool in Shared.allTools() do
        local button =
            UI.button({ parent = grid, text = Shared.titleOf(tool), style = "quiet", width = TOOL_WIDTH })
        table.insert(buttons, button)
    end
    return buttons
end

-- The scroll the cards go in, and what makes a tool's card the
-- first time it's asked for and hands back the same one after.
local function cardMaker(body: UIPanel): (tool: Shared.Tool) -> SettingsView.View
    local scroll = UI.scroll({ parent = body, width = SETTINGS_WIDTH, height = SETTINGS_HEIGHT })
    local look: SettingsView.Look = {
        width = SETTINGS_WIDTH - LIST_ROOM - 2 * sizes.gapMedium,
        nameWidth = SETTING_NAME_WIDTH,
    }
    local cards: { [string]: SettingsView.View } = {}
    return function(tool: Shared.Tool): SettingsView.View
        local card = cards[tool.name]
        if not card then
            card = SettingsView.build(scroll, tool, look)
            cards[tool.name] = card
        end
        return card
    end
end

local function build(): Window
    local panel = UI.panel({ anchor = "center", gap = sizes.gapMedium, visible = false })
    UI.label({ parent = panel, text = "Tool gun", role = "heading" })
    local body = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    local toolButtons = buildToolButtons(body)
    local cardFor = cardMaker(body)
    local bottom = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    local keys = buildKeyLine(bottom, BODY_WIDTH - DONE_WIDTH - sizes.gapLarge)
    local done = UI.button({
        parent = bottom,
        text = "Done",
        style = "primary",
        align = "center",
        width = DONE_WIDTH,
    })
    return {
        panel = panel,
        toolButtons = toolButtons,
        cardFor = cardFor,
        keys = keys,
        done = done,
    }
end

return table.freeze({ build = build })
