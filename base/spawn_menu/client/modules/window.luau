--!strict

-- ============================================================
-- The spawn menu: the window and its parts
-- ============================================================
-- A panel on its own gets the "window" box: the panel color, round
-- corners, and a soft shadow. Panels inside it have no box, so they
-- only arrange what's in them:
--
--   top     the round search box, the pill tabs, Options
--   body    side list | caption and tiles | tools (or options),
--           or the Server tab's page in its place
--   bottom  what Z undoes | tips, on one line
--
-- This file only makes the empty parts. The other modules fill
-- them in, and client/spawn_menu.luau wires them together.
-- ============================================================

local Layout = require("./layout")

local SEARCH_HELP = "Search props, weapons, tools"
local SEARCH_TIP = 'Searches every tab. Letters only need to come in order: "smll crt" finds '
    .. 'Small crate. Start with @ for one mod or # for one category, like "#props".'

export type Window = {
    window: UIPanel,
    search: UITextField,
    tabs: UITabs,
    tabsGap: UIPanel,
    optionsButton: UIButton,
    left: UIPanel,
    where: UILabel,
    gridScroll: UIScroll,
    right: UIPanel,
    toolsPanel: UIPanel,
    body: UIPanel,
    serverPage: UIPanel,
    status: UIPanel,
}

-- The tabs take only the room they need (UI.measure), so the d-pad
-- goes down from them into the tiles. A gap after them keeps
-- Options at the far right.
local function tabsWidth(tabNames: { string }): number
    local sizes = UI.getTheme().sizes
    local total = 0
    for _, name in tabNames do
        local textWidth = UI.measure(name, { textSize = sizes.bodyText })
        total += textWidth + 2 * sizes.gapLarge + sizes.gapTiny
    end
    return total
end

local function buildTop(window: UIPanel, tabNames: { string })
    local row = UI.panel({ parent = window, layout = "row", gap = Layout.GAP })
    local search = UI.textField({
        parent = row,
        placeholder = SEARCH_HELP,
        width = Layout.SEARCH_WIDTH,
        tooltip = SEARCH_TIP,
    })
    local tabs = UI.tabs({ parent = row, tabs = tabNames, width = tabsWidth(tabNames) })
    local tabsGap =
        UI.panel({ parent = row, width = math.max(0, Layout.TABS_WIDTH - tabs.width - Layout.GAP) })
    local optionsButton = UI.button({
        parent = row,
        text = "Options",
        width = Layout.OPTIONS_BUTTON_WIDTH,
        tooltip = "Look, highlight color, text size, and whether you hold or tap to open it",
    })
    return search, tabs, tabsGap, optionsButton
end

local function build(tabNames: { string }): Window
    local window = UI.panel({
        anchor = "center",
        gap = Layout.GAP,
        width = Layout.WINDOW_WIDTH,
        visible = false,
    })
    local search, tabs, tabsGap, optionsButton = buildTop(window, tabNames)

    local body = UI.panel({ parent = window, layout = "row", gap = Layout.COLUMN_GAP })
    local left = UI.panel({ parent = body })
    local middle = UI.panel({ parent = body, gap = Layout.SMALL_GAP, width = Layout.MIDDLE_WIDTH })
    local where =
        UI.label({ parent = middle, text = "", role = "small", width = Layout.MIDDLE_WIDTH })
    local gridScroll = UI.scroll({
        parent = middle,
        width = Layout.MIDDLE_WIDTH,
        height = Layout.GRID_HEIGHT,
    })
    local right = UI.panel({ parent = body, gap = Layout.SMALL_GAP, width = Layout.TOOLS_WIDTH })
    local serverPage = UI.panel({
        parent = window,
        gap = Layout.SMALL_GAP,
        height = Layout.BODY_HEIGHT,
        visible = false,
    })

    local status = UI.panel({ parent = window, layout = "row", gap = Layout.BOTTOM_GAP })
    Layout.onRefresh(function()
        window.width = Layout.WINDOW_WIDTH
        search.width = Layout.SEARCH_WIDTH
        left.width = Layout.SIDE_WIDTH
        right.width = Layout.TOOLS_WIDTH
        middle.width = Layout.MIDDLE_WIDTH
        where.width = Layout.MIDDLE_WIDTH
        gridScroll.width = Layout.MIDDLE_WIDTH
        gridScroll.height = Layout.GRID_HEIGHT
        serverPage.height = Layout.BODY_HEIGHT
        tabsGap.width = math.max(0, Layout.TABS_WIDTH - tabs.width - Layout.GAP)
    end)
    return {
        window = window,
        search = search,
        tabs = tabs,
        tabsGap = tabsGap,
        optionsButton = optionsButton,
        left = left,
        where = where,
        gridScroll = gridScroll,
        right = right,
        toolsPanel = UI.panel({ parent = right, gap = Layout.SMALL_GAP }),
        body = body,
        serverPage = serverPage,
        status = status,
    }
end

-- New tabs, when the things on the spawn list change during a game
-- (a tab whose last thing the server took away goes, a mod's new
-- one comes). The gap after them changes too, so Options stays at
-- the far right.
local function showTabs(parts: Window, tabNames: { string })
    parts.tabs.tabs = tabNames
    parts.tabs.width = tabsWidth(tabNames)
    parts.tabsGap.width = math.max(0, Layout.TABS_WIDTH - parts.tabs.width - Layout.GAP)
end

return table.freeze({
    build = build,
    showTabs = showTabs,
    SEARCH_HELP = SEARCH_HELP,
    SEARCH_TIP = SEARCH_TIP,
})
