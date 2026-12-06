--!strict

-- ============================================================
-- The main menu: the window and its top bar
-- ============================================================
-- One window over the backdrop, the same on every page:
--
--   TRUE SANDBOX | LB  Play  Servers  RB ......  Mods  Map editor  Settings  Quit
--   the page's three columns
--
-- The game's name sits over the left column. LB and RB (drawn with
-- UI.keyIcon, as the player's own buttons) change the page. Mods, the
-- map editor and Settings open the game's own windows. Quit sits at
-- the right end, where people look for it, and asks first
-- (quit_card.luau).
--
-- This file makes the window, the bar, and an empty body for each
-- page; play_page.luau and servers_page.luau fill them.
-- ============================================================

local Layout = require("./layout")

local TOOL_NAMES = { "Mods", "Map editor", "Settings", "Quit" }

export type Window = {
    window: UIPanel,
    tabs: UITabs,
    mods: UIButton,
    mapEditor: UIButton?,
    settings: UIButton,
    quit: UIButton,
    problem: UILabel,
    bodies: { UIPanel },
}

-- A tool in the bar: a quiet button that fits its name.
local function tool(parent: UIParent, text: string): UIButton
    local sizes = UI.getTheme().sizes
    return UI.button({
        parent = parent,
        text = text,
        style = "quiet",
        align = "center",
        width = UI.measure(text, { textSize = sizes.bodyText }) + 2 * Layout.TEXT_EDGE + sizes.gapLarge,
        height = Layout.TOP_HEIGHT,
    })
end

local function buildTitle(row: UIPanel): (UIPanel, UILabel)
    local holder = UI.panel({ parent = row, layout = "row", gap = 0, width = Layout.LEFT_WIDTH })
    UI.panel({ parent = holder, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    return holder, UI.label({
        parent = holder,
        text = "True Sandbox",
        role = "label",
        verticalAlign = "center",
        width = Layout.LEFT_WIDTH - Layout.TEXT_EDGE,
        height = Layout.TOP_HEIGHT,
    })
end

local function buildTools(row: UIPanel): (UIButton, UIButton?, UIButton, UIButton)
    local mods = tool(row, TOOL_NAMES[1])
    mods.pressed:connect(function()
        UI.openMods()
    end)
    local mapEditor = if Session.hasMapEditor() then tool(row, TOOL_NAMES[2]) else nil
    local settings = tool(row, TOOL_NAMES[3])
    settings.pressed:connect(UI.openSettings)
    return mods, mapEditor, settings, tool(row, TOOL_NAMES[4])
end

local function build(pageNames: { string }): Window
    local window = UI.panel({
        anchor = "center",
        box = "line",
        gap = Layout.LINE,
        width = Layout.WINDOW_WIDTH,
        height = Layout.WINDOW_HEIGHT,
    })
    local top = UI.panel({ parent = window, layout = "row", gap = Layout.LINE, height = Layout.TOP_HEIGHT })
    local titleHolder, title = buildTitle(top)
    local pages = UI.panel({ parent = top, layout = "row", gap = Layout.SMALL_GAP, grow = true })
    UI.panel({ parent = pages, box = "none", width = Layout.TEXT_EDGE - Layout.SMALL_GAP, height = 1 })
    UI.keyIcon({ parent = pages, action = "main_menu_previous" })
    local sizes = UI.getTheme().sizes
    local tabsWidth = 0
    for _, name in pageNames do
        tabsWidth += UI.measure(name, { textSize = sizes.bodyText }) + 2 * sizes.gapLarge + sizes.gapTiny
    end
    local tabs = UI.tabs({ parent = pages, tabs = pageNames, width = tabsWidth })
    UI.keyIcon({ parent = pages, action = "main_menu_next" })
    local mods, mapEditor, settings, quit = buildTools(top)

    -- If the map editor can't open, the reason shows here, in red, in
    -- the place of the page's own search row.
    local problem = UI.label({
        parent = window,
        text = "",
        role = "small",
        color = UI.getTheme().colors.red,
        visible = false,
    })
    local bodies: { UIPanel } = {}
    for index in pageNames do
        table.insert(bodies, UI.panel({
            parent = window,
            layout = "row",
            gap = Layout.LINE,
            height = Layout.BODY_HEIGHT,
            visible = index == 1,
        }))
    end

    Layout.onRefresh(function()
        window.width = Layout.WINDOW_WIDTH
        window.height = Layout.WINDOW_HEIGHT
        titleHolder.width = Layout.LEFT_WIDTH
        title.width = Layout.LEFT_WIDTH - Layout.TEXT_EDGE
        for _, body in bodies do
            body.height = Layout.BODY_HEIGHT
        end
    end)
    return {
        window = window,
        tabs = tabs,
        mods = mods,
        mapEditor = mapEditor,
        settings = settings,
        quit = quit,
        problem = problem,
        bodies = bodies,
    }
end

return table.freeze({ build = build })
