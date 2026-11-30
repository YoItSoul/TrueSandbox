--!strict

-- ============================================================
-- The main menu: Find a server's search, sorting and filters
-- ============================================================
-- Three rows above the list:
--
--   Search · Every mode ▾ · Every tag ▾ · Refresh · Quick join
--   Sort [Players | Ping | Name] · Hide full · Hide empty ·
--   Hide locked
--   [Every server | Favorites] and the status line beside them
--
-- The widgets hold the player's choices themselves (the text in
-- the box, the picked tab, the switches), so filtersOf and orderOf
-- just read them when the list is put in order. The game modes in
-- the mode filter come from the list, busiest first, and the tags
-- (the few words each server's host picked, like "build" or "eu")
-- the most used first.
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")
local ServerChoice = require("./server_choice")

local EVERY_MODE = "Every mode"
local EVERY_TAG = "Every tag"
local VIEW_NAMES = { "Every server", "Favorites" }
local FAVORITES_VIEW = 2
local SORT_ORDERS: { ServerChoice.SortOrder } = { "players", "ping", "name" }
local SORT_NAMES = { "Players", "Ping", "Name" }
local SORT_HELP = "Most players first, lowest ping first, or by name"
local QUICK_JOIN_HELP = "Joins the busiest server with room for you, no password, and a good ping."
local LOCKED_HELP = "Servers that need a password"
local SEARCH_HELP = "Names, game modes, maps, and tags"
local TAG_HELP = "Words each server's host picked to say what it's like"
local VIEW_HELP = "Your favorites, even when they aren't on the list."

export type Controls = {
    search: UITextField,
    mode: UIDropdown,
    tag: UIDropdown,
    refresh: UIButton,
    quickJoin: UIButton,
    sort: UITabs,
    hideFull: UICheckbox,
    hideEmpty: UICheckbox,
    hideLocked: UICheckbox,
    view: UITabs,
    viewRow: UIPanel,
    modes: { string },
    tags: { string },
}

local function viewHelp(): string
    local how = MenuKeys.markOn("a server")
    return if how then `{VIEW_HELP} {how} to add it.` else VIEW_HELP
end

local function buildSortTabs(row: UIPanel): UITabs
    local group = UI.panel({ parent = row, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = group, text = "Sort", role = "caption", verticalAlign = "center" })
    return UI.tabs({
        parent = group,
        tabs = SORT_NAMES,
        selected = 1,
        width = Layout.SORT_WIDTH,
        tooltip = SORT_HELP,
    })
end

local function build(page: UIPanel): Controls
    local bar = UI.panel({ parent = page, layout = "row", gap = Layout.GAP })
    local search = UI.textField({
        parent = bar,
        placeholder = "Search",
        width = Layout.SEARCH_WIDTH,
        tooltip = SEARCH_HELP,
    })
    local mode =
        UI.dropdown({ parent = bar, options = { EVERY_MODE }, width = Layout.MODE_FILTER_WIDTH })
    local tag = UI.dropdown({
        parent = bar,
        options = { EVERY_TAG },
        width = Layout.TAG_FILTER_WIDTH,
        tooltip = TAG_HELP,
    })
    local refresh = UI.button({
        parent = bar,
        text = "Refresh",
        align = "center",
        width = Layout.REFRESH_WIDTH,
    })
    local quickJoin = UI.button({
        parent = bar,
        text = "Quick join",
        style = "primary",
        align = "center",
        enabled = false,
        width = Layout.QUICK_JOIN_WIDTH,
        tooltip = QUICK_JOIN_HELP,
    })
    local row = UI.panel({ parent = page, layout = "row", gap = Layout.GAP })
    local sort = buildSortTabs(row)
    local hideFull = UI.checkbox({ parent = row, text = "Hide full" })
    local hideEmpty = UI.checkbox({ parent = row, text = "Hide empty" })
    local hideLocked = UI.checkbox({ parent = row, text = "Hide locked", tooltip = LOCKED_HELP })
    local viewRow = UI.panel({ parent = page, layout = "row", gap = Layout.COLUMN_GAP })
    return {
        search = search,
        mode = mode,
        tag = tag,
        refresh = refresh,
        quickJoin = quickJoin,
        sort = sort,
        hideFull = hideFull,
        hideEmpty = hideEmpty,
        hideLocked = hideLocked,
        view = UI.tabs({
            parent = viewRow,
            tabs = VIEW_NAMES,
            selected = 1,
            width = Layout.VIEW_TABS_WIDTH,
            tooltip = viewHelp(),
        }),
        viewRow = viewRow,
        modes = {},
        tags = {},
    }
end

local function isShowingFavorites(controls: Controls): boolean
    return controls.view.selected == FAVORITES_VIEW
end

local function filtersOf(controls: Controls): ServerChoice.Filters
    return {
        search = controls.search.text,
        mode = controls.modes[controls.mode.selected - 1],
        tag = controls.tags[controls.tag.selected - 1],
        favoritesOnly = isShowingFavorites(controls),
        hideFull = controls.hideFull.checked,
        hideEmpty = controls.hideEmpty.checked,
        hideLocked = controls.hideLocked.checked,
    }
end

local function orderOf(controls: Controls): ServerChoice.SortOrder
    return SORT_ORDERS[controls.sort.selected] or "players"
end

-- Puts these names in a filter after its "Every ..." choice,
-- keeping the picked one picked while it's still there.
local function fillFilter(filter: UIDropdown, every: string, old: { string }, new: { string })
    local picked = old[filter.selected - 1]
    local options = { every }
    local selected = 1
    for index, name in new do
        table.insert(options, name)
        if name == picked then
            selected = index + 1
        end
    end
    filter.options = options
    filter.selected = selected
end

-- Lists the modes and tags on the list in their filters.
local function fillFilters(controls: Controls, servers: { ListedServer })
    local modes, tags = ServerChoice.modeNames(servers), ServerChoice.tagNames(servers)
    fillFilter(controls.mode, EVERY_MODE, controls.modes, modes)
    fillFilter(controls.tag, EVERY_TAG, controls.tags, tags)
    controls.modes, controls.tags = modes, tags
end

local function clear(controls: Controls)
    controls.search.text = ""
    controls.mode.selected = 1
    controls.tag.selected = 1
    controls.hideFull.checked = false
    controls.hideEmpty.checked = false
    controls.hideLocked.checked = false
end

-- Calls back whenever the player changes the search, the mode,
-- the sort, or a switch.
local function onChanged(controls: Controls, callback: () -> ())
    controls.search.changed:connect(function(_text: string)
        callback()
    end)
    for _, choice in { controls.mode, controls.tag } do
        choice.changed:connect(function(_selected: number)
            callback()
        end)
    end
    for _, tabs in { controls.sort, controls.view } do
        tabs.changed:connect(function(_selected: number)
            callback()
        end)
    end
    for _, switch in { controls.hideFull, controls.hideEmpty, controls.hideLocked } do
        switch.changed:connect(function(_isOn: boolean)
            callback()
        end)
    end
end

return table.freeze({
    build = build,
    filtersOf = filtersOf,
    orderOf = orderOf,
    isShowingFavorites = isShowingFavorites,
    viewHelp = viewHelp,
    fillFilters = fillFilters,
    clear = clear,
    onChanged = onChanged,
})
