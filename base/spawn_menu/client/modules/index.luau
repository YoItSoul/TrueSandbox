--!strict

-- ============================================================
-- The spawn menu: the index
-- ============================================================
-- A flat list on the left, no tree, under three headings:
--
--   LISTS        Favorites, Recent
--   CATEGORIES   every category on this tab
--   MODS         every mod with something on this tab
--
-- Each row says how many things it holds, at its right end. Pick a
-- row and the grid shows only those (pick it again for everything);
-- the picked row is marked. Right-click a mod to hide everything
-- from it, and again to bring it back.
--
-- The list is made once. When the tab, the picked row, or what
-- you've saved changes, `update` changes the rows it already has:
-- their names, counts, and the mark. Categories and Mods keep as
-- many rows as the busiest tab has needed and hide the rest
-- (grid.luau says why a list keeps its widgets). Each shows
-- MOST_ROWS at most, so a mod with a thousand categories can't use
-- up the widgets a mod may have; the rest are a search away.
-- ============================================================

local Catalog = require("./catalog")
local Inset = require("./inset")
local Layout = require("./layout")
local Memory = require("./memory")

local MOST_ROWS = 40
local COUNT_WIDTH = 40

export type Index = {
    update: (entries: { Catalog.Entry }, tab: string, current: Catalog.View) -> (),
}

type Callbacks = {
    onView: (Catalog.View) -> (),
    onChanged: () -> (),
}

-- A row and what it shows now. Its handlers read `view` when they
-- run, so the same row can show something else later.
type Row = { card: UICard, name: UILabel, count: UILabel, view: Catalog.View, isPicked: boolean }

type Group = { heading: UILabel, rows: { Row }, holder: UIPanel }

local function sameView(first: Catalog.View, second: Catalog.View): boolean
    return first.section == second.section and first.value == second.value
end

local function heading(parent: UIParent, text: string): UILabel
    return Inset.heading(parent, text, Layout.INDEX_ROW_WIDTH)
end

local function newRow(group: Group, callbacks: Callbacks, onRightClick: ((Row) -> ())?): Row
    local height = Layout.ROW
    local card = UI.card({
        parent = group.holder,
        layout = "row",
        gap = 0,
        style = "marked",
        width = Layout.INDEX_ROW_WIDTH,
        height = height,
    })
    local row: Row = {
        card = card,
        name = UI.label({
            parent = card,
            text = "",
            verticalAlign = "center",
            width = Layout.INDEX_ROW_WIDTH - 2 * Layout.CARD_EDGE - COUNT_WIDTH,
            height = height,
        }),
        count = UI.label({
            parent = card,
            text = "",
            role = "number",
            align = "end",
            verticalAlign = "center",
            width = COUNT_WIDTH,
            height = height,
        }),
        view = { section = "all" },
        isPicked = false,
    }
    card.pressed:connect(function()
        callbacks.onView(if row.isPicked then { section = "all" } else row.view)
    end)
    if onRightClick then
        card.secondaryPressed:connect(function()
            onRightClick(row)
        end)
    end
    table.insert(group.rows, row)
    return row
end

local function newGroup(parent: UIParent, title: string): Group
    local holder = UI.panel({ parent = parent, gap = 0 })
    return { heading = heading(holder, title), rows = {}, holder = holder }
end

-- Row number `index` shows `view`; picking the row already picked
-- goes back to everything on the tab.
local function showRow(
    group: Group,
    index: number,
    make: () -> Row,
    text: string,
    view: Catalog.View,
    count: number,
    current: Catalog.View
)
    local row = group.rows[index] or make()
    local isPicked = sameView(view, current)
    row.view = view
    row.isPicked = isPicked
    -- One line: a name too long for the row is cut short with "…".
    row.name.text = UI.fit(text, row.name.width, { textSize = UI.getTheme().sizes.bodyText })
    row.count.text = tostring(count)
    row.card.selected = isPicked
    row.card.visible = true
end

local function hideFrom(group: Group, first: number)
    for index = first, #group.rows do
        group.rows[index].card.visible = false
    end
end

local function build(parent: UIParent, callbacks: Callbacks): Index
    local column = UI.scroll({
        parent = parent,
        width = Layout.INDEX_WIDTH,
        height = Layout.BODY_HEIGHT,
        gap = Layout.SMALL_GAP,
    })
    local groups: { Group } = {}
    Layout.onRefresh(function()
        column.width = Layout.INDEX_WIDTH
        column.height = Layout.BODY_HEIGHT
        for _, group in groups do
            group.heading.width = Layout.INDEX_ROW_WIDTH - Layout.TEXT_EDGE
            for _, row in group.rows do
                row.card.width = Layout.INDEX_ROW_WIDTH
                row.name.width = Layout.INDEX_ROW_WIDTH - 2 * Layout.CARD_EDGE - COUNT_WIDTH
            end
        end
    end)
    local lists = newGroup(column, "Lists")
    local categories = newGroup(column, "Categories")
    local mods = newGroup(column, "Mods")
    groups = { lists, categories, mods }
    local function hideMod(row: Row)
        Memory.toggleHidden(row.view.value or "")
        callbacks.onChanged()
    end
    local makers = {
        lists = function()
            return newRow(lists, callbacks)
        end,
        categories = function()
            return newRow(categories, callbacks)
        end,
        mods = function()
            return newRow(mods, callbacks, hideMod)
        end,
    }

    local function update(entries: { Catalog.Entry }, tab: string, current: Catalog.View)
        local onTab = {}
        local names: { [string]: string } = {}
        for _, entry in entries do
            if entry.tab == tab then
                table.insert(onTab, entry)
                names[entry.source] = entry.sourceName
            end
        end
        local counts = Catalog.countAll(entries, tab, Memory.current())
        showRow(lists, 1, makers.lists, "Favorites", { section = "favorites" }, counts.favorites, current)
        showRow(lists, 2, makers.lists, "Recent", { section = "recent" }, counts.recent, current)

        local categoryNames = Catalog.namesOf(onTab, "category")
        local shownCategories = math.min(#categoryNames, MOST_ROWS)
        for index = 1, shownCategories do
            local name = categoryNames[index]
            local view: Catalog.View = { section = "category", value = name }
            showRow(categories, index, makers.categories, name, view, counts.categories[name] or 0, current)
        end
        hideFrom(categories, shownCategories + 1)

        local hidden = Memory.current().hidden
        local sources = Catalog.namesOf(onTab, "source")
        local shownSources = math.min(#sources, MOST_ROWS)
        for index = 1, shownSources do
            local source = sources[index]
            local isHidden = table.find(hidden, source) ~= nil
            local text = names[source] .. (if isHidden then " (hidden)" else "")
            local view: Catalog.View = { section = "source", value = source }
            showRow(mods, index, makers.mods, text, view, counts.sources[source] or 0, current)
        end
        hideFrom(mods, shownSources + 1)
    end

    return { update = update }
end

return table.freeze({ build = build })
