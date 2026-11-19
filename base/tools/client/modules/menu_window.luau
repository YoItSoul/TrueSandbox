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
-- Every tool is a quiet button (look = "quiet"), and
-- client/tool_menu.luau makes the picked one the highlight pill.
-- The settings sit in a scroll of a fixed height, so the window
-- stays the same size whichever tool is picked and the tool
-- buttons never move under the pointer. A scroll keeps room for
-- the focus ring inside each edge, and its bar takes gapMedium, so
-- a card in it is LIST_ROOM narrower than the scroll. Each tool's
-- card comes from settings_view.luau.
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
    settings: { [string]: SettingsView.View },
    keys: UILabel,
    done: UIButton,
}

local sizes = UI.getTheme().sizes
local LIST_ROOM = sizes.gapMedium + 2 * (sizes.focusRing + sizes.focusGap)
local BODY_WIDTH = TOOL_COLUMNS * TOOL_WIDTH
    + (TOOL_COLUMNS - 1) * sizes.gapTiny
    + sizes.gapLarge
    + SETTINGS_WIDTH

-- "E, Done, or B", or "Done or B" with no key on use.
local function spokenList(names: { string }): string
    if #names < 3 then
        return table.concat(names, " or ")
    end
    return `{table.concat(names, ", ", 1, #names - 1)}, or {names[#names]}`
end

-- "R picks the next tool  ·  E, Done, or B closes this", with the
-- keys the player has now (key_words.luau). On a controller the
-- last one is the button on ui_cancel, the menus' back action; on
-- a keyboard that's Escape, which opens the pause menu instead, so
-- it's left out.
local function keyHelp(): string
    local words = KeyWords.current({ "use", "reload" })
    local closers = { "Done" }
    if words.use then
        table.insert(closers, 1, words.use)
    end
    local backButton = if Input.lastDevice() == "controller"
        then Input.action("ui_cancel").keyText
        else nil
    if backButton then
        table.insert(closers, backButton)
    end
    local closing = `{spokenList(closers)} closes this`
    return if words.reload then `{words.reload} picks the next tool  ·  {closing}` else closing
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
    for _, tool in Shared.TOOLS do
        local button =
            UI.button({ parent = grid, text = tool.name, look = "quiet", width = TOOL_WIDTH })
        table.insert(buttons, button)
    end
    return buttons
end

local function buildSettings(body: UIPanel): { [string]: SettingsView.View }
    local scroll = UI.scroll({ parent = body, width = SETTINGS_WIDTH, height = SETTINGS_HEIGHT })
    local look: SettingsView.Look = {
        width = SETTINGS_WIDTH - LIST_ROOM - 2 * sizes.gapMedium,
        nameWidth = SETTING_NAME_WIDTH,
    }
    local views: { [string]: SettingsView.View } = {}
    for _, tool in Shared.TOOLS do
        views[tool.name] = SettingsView.build(scroll, tool, look)
    end
    return views
end

local function build(): Window
    local panel = UI.panel({ anchor = "center", gap = sizes.gapMedium, visible = false })
    UI.label({ parent = panel, text = "Tool gun", role = "heading" })
    local body = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    local toolButtons = buildToolButtons(body)
    local settings = buildSettings(body)
    local bottom = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    local keys = UI.label({
        parent = bottom,
        text = "",
        role = "small",
        verticalAlign = "center",
        width = BODY_WIDTH - DONE_WIDTH - sizes.gapLarge,
    })
    local done = UI.button({
        parent = bottom,
        text = "Done",
        look = "primary",
        align = "center",
        width = DONE_WIDTH,
    })
    return {
        panel = panel,
        toolButtons = toolButtons,
        settings = settings,
        keys = keys,
        done = done,
    }
end

return table.freeze({ build = build, keyHelp = keyHelp })
