--!strict

-- ============================================================
-- The spawn menu: the side list
-- ============================================================
-- Three sections (UI.section) that fold away when you click their
-- titles, and stay how you left them:
--
--   Home        Recent, Favorites, and New (things you haven't
--               seen in this menu before), each only once it has
--               something in it, and the section only then too
--   Categories  everything on this tab, or one category
--   Sources     the base game and each mod. Right-click a source
--               to hide everything from it; right-click again to
--               bring it back.
--
-- Each row says how many things it would show, so you can tell
-- at a glance where things are.
--
-- The list is made once. When the tab, the picked row, or what
-- you've saved changes, `update` changes the rows it already has:
-- their counts, their names, the highlight. Categories and Sources
-- keep as many rows as the busiest tab has needed and hide the
-- rest, so a tab with fewer categories doesn't destroy any.
-- tiles.luau does the same with tiles, and says why.
--
-- Each section shows MOST_ROWS rows at most. A mod could give
-- every one of its thousand things a category of its own, and a
-- row is three widgets, so without a limit the list alone could
-- pass the 2,000 widgets a mod may have. Past the limit, one line
-- says how many more there are and how to find them with search.
-- ============================================================

local Catalog = require("./catalog")
local Layout = require("./layout")
local ListRow = require("./list_row")
local Memory = require("./memory")

export type Sidebar = {
    update: (entries: { Catalog.Entry }, tab: string, current: Catalog.View) -> (),
}

type Callbacks = {
    onView: (Catalog.View) -> (),
    onChanged: () -> (),
}

-- A row and what it shows now. Its handlers read `view` when they
-- run, so the same row can show something else later.
type Slot = {
    row: ListRow.Row,
    view: Catalog.View,
}

-- One section, the rows it has made so far, and the line that
-- says how many more there are past MOST_ROWS (made when first
-- needed).
type Group = {
    section: UISection,
    slots: { Slot },
    callbacks: Callbacks,
    tooltip: string?,
    onRightClick: ((Slot) -> ())?,
    more: UILabel?,
}

-- What one update needs to know.
type Context = {
    onTab: { Catalog.Entry },
    counts: Catalog.Counts,
    current: Catalog.View,
}

local HIDE_TIP = "Right-click to hide or show everything from it"
local MOST_ROWS = 40
local HOME_ROWS: { { text: string, view: Catalog.View, help: string } } = {
    { text = "Recent", view = { section = "recent" }, help = "What you spawned lately" },
    {
        text = "Favorites",
        view = { section = "favorites" },
        help = "Point at a tile and press F to add it here",
    },
    {
        text = "New",
        view = { section = "new" },
        help = "Things you haven't seen in this menu yet",
    },
}

local function sameView(first: Catalog.View, second: Catalog.View): boolean
    return first.section == second.section and first.value == second.value
end

-- The readable name of each source id on this tab.
local function sourceNames(entries: { Catalog.Entry }): { [string]: string }
    local names = {}
    for _, entry in entries do
        names[entry.source] = entry.sourceName
    end
    return names
end

-- ============================================================
-- Making rows, once
-- ============================================================

local function addGroup(
    column: UIScroll,
    callbacks: Callbacks,
    title: string,
    isOpen: boolean,
    tooltip: string?
): Group
    local section = UI.section({
        parent = column,
        title = title,
        expanded = isOpen,
        gap = Layout.TINY_GAP,
    })
    return {
        section = section,
        slots = {},
        callbacks = callbacks,
        tooltip = tooltip,
        onRightClick = nil,
        more = nil,
    }
end

local function addSlot(group: Group, tooltip: string?): Slot
    local row = ListRow.build({
        parent = group.section,
        text = "",
        note = "0",
        width = Layout.SIDE_ROW_WIDTH,
        isPicked = false,
        tooltip = tooltip,
    })
    local slot: Slot = { row = row, view = { section = "all" } }
    row.card.pressed:connect(function()
        group.callbacks.onView(slot.view)
    end)
    local onRightClick = group.onRightClick
    if onRightClick then
        row.card.secondaryPressed:connect(function()
            onRightClick(slot)
        end)
    end
    table.insert(group.slots, slot)
    return slot
end

-- ============================================================
-- Changing rows
-- ============================================================

-- Row number `index` of a group shows `view`, with how many things
-- it holds, made the first time a tab needs that many rows.
local function showRow(
    context: Context,
    group: Group,
    index: number,
    text: string,
    view: Catalog.View,
    count: number
)
    local slot = group.slots[index] or addSlot(group, group.tooltip)
    slot.view = view
    ListRow.change(slot.row, text, tostring(count), sameView(view, context.current))
    slot.row.card.visible = true
end

local function hideRowsFrom(group: Group, first: number)
    for index = first, #group.slots do
        group.slots[index].row.card.visible = false
    end
end

-- The line under a section that's past MOST_ROWS: how many rows
-- it left out, and how search finds them ("#" for a category, "@"
-- for a mod).
local function showMore(group: Group, leftOut: number, what: string, searchMark: string)
    if leftOut > 0 then
        local line = group.more
            or UI.label({
                parent = group.section,
                text = "",
                role = "small",
                width = Layout.SIDE_ROW_WIDTH,
            })
        group.more = line
        line.text = `{leftOut} more {what}: search {searchMark}name`
    end
    if group.more then
        group.more.visible = leftOut > 0
    end
end

local function showCategories(context: Context, group: Group)
    showRow(context, group, 1, "Everything", { section = "all" }, context.counts.all)
    local categories = Catalog.namesOf(context.onTab, "category")
    local shown = math.min(#categories, MOST_ROWS - 1)
    for index = 1, shown do
        local category = categories[index]
        local view: Catalog.View = { section = "category", value = category }
        showRow(context, group, index + 1, category, view, context.counts.categories[category] or 0)
    end
    hideRowsFrom(group, shown + 2)
    showMore(group, #categories - shown, "categories", "#")
end

local function showSources(context: Context, group: Group)
    local names = sourceNames(context.onTab)
    local hidden = Memory.current().hidden
    local sources = Catalog.namesOf(context.onTab, "source")
    local shown = math.min(#sources, MOST_ROWS)
    for index = 1, shown do
        local source = sources[index]
        local isHidden = table.find(hidden, source) ~= nil
        local text = names[source] .. (if isHidden then " (hidden)" else "")
        local view: Catalog.View = { section = "source", value = source }
        showRow(context, group, index, text, view, context.counts.sources[source] or 0)
    end
    hideRowsFrom(group, shown + 1)
    showMore(group, #sources - shown, "mods", "@")
end

-- ============================================================
-- The list
-- ============================================================

-- `afterHome`, if given, adds its own section under Home, like
-- the list of what you've done (undo_list.luau).
local function build(parent: UIParent, callbacks: Callbacks, afterHome: ((column: UIScroll) -> ())?): Sidebar
    local column = UI.scroll({
        parent = parent,
        width = Layout.SIDE_WIDTH,
        height = Layout.BODY_HEIGHT,
        gap = Layout.SMALL_GAP,
    })
    Layout.onRefresh(function()
        column.height = Layout.BODY_HEIGHT
    end)
    local home = addGroup(column, callbacks, "Home", true)
    for _, line in HOME_ROWS do
        addSlot(home, line.help)
    end
    if afterHome then
        afterHome(column)
    end
    local categories = addGroup(column, callbacks, "Categories", true)
    local sources = addGroup(column, callbacks, "Sources", false, HIDE_TIP)
    sources.onRightClick = function(slot)
        Memory.toggleHidden(slot.view.value or "")
        callbacks.onChanged()
    end

    local function update(entries: { Catalog.Entry }, tab: string, current: Catalog.View)
        local onTab = {}
        for _, entry in entries do
            if entry.tab == tab then
                table.insert(onTab, entry)
            end
        end
        local counts = Catalog.countAll(entries, tab, Memory.current())
        local context: Context = { onTab = onTab, counts = counts, current = current }
        local homeCounts = { counts.recent, counts.favorites, counts.new }
        local isHomeEmpty = true
        for index, line in HOME_ROWS do
            showRow(context, home, index, line.text, line.view, homeCounts[index])
            local isShown = homeCounts[index] > 0 or sameView(line.view, current)
            home.slots[index].row.card.visible = isShown
            isHomeEmpty = isHomeEmpty and not isShown
        end
        home.section.visible = not isHomeEmpty
        showCategories(context, categories)
        showSources(context, sources)
    end

    return { update = update }
end

return table.freeze({ build = build })
