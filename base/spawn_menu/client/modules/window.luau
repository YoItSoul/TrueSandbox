--!strict

-- ============================================================
-- The spawn menu: the window and its parts
-- ============================================================
-- One window panel, its parts with no box of their own, so they
-- only arrange what's in them:
--
--   top     the search box (as wide as the index), LB, the kind
--           tabs, RB, and "TOOLS" over the tools column
--   body    index | the picture grid | tools and settings over
--           History
--   page    in the body's place for the Server and Options tabs
--
-- This file only makes the empty parts. The other modules fill
-- them in, and client/spawn_menu.luau wires them together.
-- ============================================================

local Layout = require("./layout")

local SEARCH_HELP = "search"
local SEARCH_TIP = 'Searches every tab. Letters only need to come in order: "smll crt" finds '
    .. 'Small crate. Start with @ for one mod or # for one category, like "#props".'

export type Window = {
    window: UIPanel,
    search: UITextField,
    tabs: UITabs,
    toolsTitle: UILabel,
    body: UIPanel,
    index: UIPanel,
    grid: UIScroll,
    tools: UIPanel,
    history: UIPanel,
    page: UIPanel,
}

-- The tabs take only the room they need (UI.measure), with LB at
-- their left and RB at their right; what's left of the row goes
-- before TOOLS. On a narrow screen their text gets smaller, down to
-- the theme's small text, until they fit between the search and
-- TOOLS.
local KEY_ROOM = 64 -- each of LB and RB, with its gap

local function tabsWidth(tabNames: { string }, textSize: number): number
    local sizes = UI.getTheme().sizes
    local total = 0
    for _, name in tabNames do
        local textWidth = UI.measure(name, { textSize = textSize })
        total += textWidth + 2 * sizes.gapLarge + sizes.gapTiny
    end
    return total
end

local function fittingTextSize(tabNames: { string }): number
    local sizes = UI.getTheme().sizes
    local room = Layout.INSIDE_WIDTH - Layout.SEARCH_WIDTH - Layout.TOOLS_WIDTH - 2 * KEY_ROOM
    local size = sizes.bodyText
    while size > sizes.smallText and tabsWidth(tabNames, size) > room do
        size -= 1
    end
    return size
end

local function sizeTabs(tabs: UITabs, tabNames: { string })
    local size = fittingTextSize(tabNames)
    tabs.textSize = size
    tabs.width = tabsWidth(tabNames, size)
end

local function buildTop(window: UIPanel, tabNames: { string })
    local row = UI.panel({ parent = window, layout = "row", gap = 0, height = Layout.TOP_HEIGHT })
    local search = UI.textField({
        parent = row,
        placeholder = SEARCH_HELP,
        width = Layout.SEARCH_WIDTH,
        tooltip = SEARCH_TIP,
    })
    local kinds = UI.panel({ parent = row, layout = "row", gap = Layout.SMALL_GAP, grow = true })
    UI.keyIcon({ parent = kinds, action = "spawn_previous_tab" })
    local tabs = UI.tabs({ parent = kinds, tabs = tabNames })
    sizeTabs(tabs, tabNames)
    UI.keyIcon({ parent = kinds, action = "spawn_next_tab" })
    -- TOOLS keeps in from the line above the tools column.
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    local toolsTitle = UI.label({
        parent = row,
        text = "Tools",
        role = "label",
        verticalAlign = "center",
        width = Layout.TOOLS_WIDTH - Layout.TEXT_EDGE,
        height = Layout.TOP_HEIGHT,
    })
    return search, tabs, toolsTitle
end

local function build(tabNames: { string }): Window
    -- "line": a one-pixel edge and no room inside it, so the columns
    -- get the whole width.
    local window = UI.panel({
        anchor = "center",
        box = "line",
        gap = Layout.LINE,
        width = Layout.WINDOW_WIDTH,
        height = Layout.WINDOW_HEIGHT,
        visible = false,
    })
    local search, tabs, toolsTitle = buildTop(window, tabNames)

    local body = UI.panel({ parent = window, layout = "row", gap = Layout.LINE, height = Layout.BODY_HEIGHT })
    local index = UI.panel({ parent = body, width = Layout.INDEX_WIDTH, height = Layout.BODY_HEIGHT })
    local grid = UI.scroll({ parent = body, width = Layout.GRID_WIDTH, height = Layout.BODY_HEIGHT, gap = 0 })
    local right = UI.panel({ parent = body, gap = Layout.LINE, width = Layout.TOOLS_WIDTH })
    local tools = UI.panel({ parent = right, layout = "row", gap = Layout.LINE, height = Layout.TOOLS_HEIGHT })
    local history = UI.panel({ parent = right, height = Layout.HISTORY_HEIGHT })
    local page = UI.panel({
        parent = window,
        gap = Layout.SMALL_GAP,
        height = Layout.BODY_HEIGHT,
        visible = false,
    })

    Layout.onRefresh(function()
        window.width = Layout.WINDOW_WIDTH
        window.height = Layout.WINDOW_HEIGHT
        search.width = Layout.SEARCH_WIDTH
        sizeTabs(tabs, tabs.tabs)
        toolsTitle.width = Layout.TOOLS_WIDTH - Layout.TEXT_EDGE
        body.height = Layout.BODY_HEIGHT
        index.width = Layout.INDEX_WIDTH
        index.height = Layout.BODY_HEIGHT
        right.width = Layout.TOOLS_WIDTH
        grid.width = Layout.GRID_WIDTH
        grid.height = Layout.BODY_HEIGHT
        tools.height = Layout.TOOLS_HEIGHT
        history.height = Layout.HISTORY_HEIGHT
        page.height = Layout.BODY_HEIGHT
    end)
    return {
        window = window,
        search = search,
        tabs = tabs,
        toolsTitle = toolsTitle,
        body = body,
        index = index,
        grid = grid,
        tools = tools,
        history = history,
        page = page,
    }
end

-- New tabs, when the things on the spawn list change during a game
-- (a tab whose last thing the server took away goes, a mod's new
-- one comes), or the Server tab comes or goes.
local function showTabs(parts: Window, tabNames: { string })
    parts.tabs.tabs = tabNames
    sizeTabs(parts.tabs, tabNames)
end

return table.freeze({
    build = build,
    showTabs = showTabs,
    SEARCH_HELP = SEARCH_HELP,
})
