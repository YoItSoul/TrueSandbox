--!strict

-- ============================================================
-- The main menu: the picker
-- ============================================================
-- A full screen for picking a map or a game mode, made for
-- hundreds of them and still plain with three:
--
--   Back  Pick a map for Sandbox        [search]  [sort]
--   LB  Fits Sandbox 28  Favorites 9  Played before 12  All maps 100  RB
--   Made by        | Made for Sandbox · 10           | the one you
--   Everyone 100   | [tile] [tile] [tile] [tile]     | point at, and
--   Little Lamp 12 | [tile] [tile] [tile] [tile]     | the button
--   ...            | Maps 1 to 12 of 28. 72 more...  | that picks it
--
-- The tab you start on shows what fits the other tile's choice,
-- best fits first; the rest are under the last tab, dimmed, each
-- with why it doesn't fit. The filter column only shows past
-- Layout.FILTERS_FROM things. Typing anywhere searches names and
-- makers (X on a controller), and B, Escape, or Back closes it with
-- nothing changed.
--
-- It's made once, hidden, and filled each time it opens, so it
-- opens at once. The grid only makes the tiles that fit
-- (picker_grid.luau).
-- ============================================================

local Layout = require("./layout")
local PickerDetails = require("./picker_details")
local PickerGrid = require("./picker_grid")

local SORT_NAMES = { "Best fit", "Name", "Played lately" }
local MOST_TABS = 4
local EVERYONE = "Everyone"

export type Entry = PickerGrid.Item & {
    authors: { string },
    search: string,
    lastPlayed: number?,
    details: PickerDetails.Shown,
}

export type Tab = {
    name: string,
    includes: (entry: Entry) -> boolean,
    note: string?,
    empty: (string | () -> string)?,
}

export type Request = {
    title: string,
    plural: string,
    entries: { Entry },
    tabs: { Tab },
    chosen: string?,
    pick: (entry: Entry) -> (),
    favorite: (entry: Entry) -> (),
}

export type Picker = {
    screen: UIPanel,
    open: (request: Request) -> (),
    close: () -> (),
    isOpen: () -> boolean,
    stepTab: (by: number) -> (),
    pageBy: (screens: number) -> (),
    scrollBy: (lines: number) -> (),
    focusSearch: () -> (),
    typed: (letter: string) -> (),
    favoritePointed: () -> (),
    refresh: () -> (),
    pointed: () -> Entry?,
}

type Maker = { name: string, count: number }

local function makersOf(entries: { Entry }): { Maker }
    local counts: { [string]: number } = {}
    for _, entry in entries do
        for _, author in entry.authors do
            counts[author] = (counts[author] or 0) + 1
        end
    end
    local makers: { Maker } = {}
    for name, count in counts do
        table.insert(makers, { name = name, count = count })
    end
    table.sort(makers, function(first: Maker, second: Maker): boolean
        if first.count ~= second.count then
            return first.count > second.count
        end
        return first.name < second.name
    end)
    return makers
end

local function sorter(sortIndex: number): (first: Entry, second: Entry) -> boolean
    local function byName(first: Entry, second: Entry): boolean
        return string.lower(first.name) < string.lower(second.name)
    end
    local function byPlayed(first: Entry, second: Entry): boolean
        local one, two = first.lastPlayed or 0, second.lastPlayed or 0
        return if one ~= two then one > two else byName(first, second)
    end
    if sortIndex == 2 then
        return byName
    elseif sortIndex == 3 then
        return byPlayed
    end
    return function(first, second)
        if first.group ~= second.group then
            return first.group < second.group
        end
        return byPlayed(first, second)
    end
end

local function chip(parent: UIParent, text: string): UIPanel
    local panel = UI.panel({ parent = parent, box = "inset" })
    UI.label({ parent = panel, text = text, role = "caption", verticalAlign = "center" })
    return panel
end

type Header = { title: UILabel, back: UIButton, search: UITextField, sort: UIDropdown }

local function buildHeader(screen: UIPanel): Header
    local row = UI.panel({
        parent = screen,
        layout = "row",
        gap = Layout.COLUMN_GAP,
        width = Layout.INSIDE_WIDTH,
    })
    local back = UI.button({
        parent = row,
        text = "Back",
        style = "quiet",
        tooltip = "Close without changing anything",
    })
    local title = UI.label({
        parent = row,
        text = "",
        role = "title",
        verticalAlign = "center",
        grow = true,
    })
    local search = UI.textField({
        parent = row,
        placeholder = "Search",
        width = Layout.PICKER_SEARCH_WIDTH,
        tooltip = "Searches names, who made them, and a map's tags. Typing anywhere here searches too.",
    })
    local sort = UI.dropdown({
        parent = row,
        options = SORT_NAMES,
        width = Layout.PICKER_SORT_WIDTH,
    })
    return { title = title, back = back, search = search, sort = sort }
end

local function build(onClose: () -> ()): Picker
    local screen = UI.panel({
        anchor = "top_center",
        offset = { x = 0, y = Layout.EDGE / 2 },
        gap = Layout.GAP,
        width = Layout.INSIDE_WIDTH,
        visible = false,
    })
    local header = buildHeader(screen)
    local tabsRow = UI.panel({ parent = screen, layout = "row", gap = Layout.TINY_GAP })
    local before = chip(tabsRow, "LB")
    local tabButtons: { UIButton } = {}
    for _ = 1, MOST_TABS do
        table.insert(tabButtons, UI.button({ parent = tabsRow, text = "", style = "quiet" }))
    end
    local after = chip(tabsRow, "RB")
    -- The grid starts under the tabs and the details card ends at
    -- the right edge, whether or not the makers column shows: the
    -- room it leaves goes between them.
    local body = UI.panel({
        parent = screen,
        layout = "row",
        gap = Layout.COLUMN_GAP,
        width = Layout.INSIDE_WIDTH,
    })
    local filters = UI.panel({
        parent = body,
        box = "card",
        gap = Layout.TINY_GAP,
        width = Layout.FILTERS_WIDTH,
        height = Layout.GRID_HEIGHT,
    })
    local makersRoom = Layout.GRID_HEIGHT - 2 * Layout.CARD_EDGE - Layout.GROUP_LINE_HEIGHT
    local makerRows = math.floor(makersRoom / (Layout.ROW_HEIGHT + Layout.TINY_GAP))
    local mostMakers = math.max(1, makerRows - 1)
    UI.label({
        parent = filters,
        text = "Made by",
        role = "caption",
        color = UI.getTheme().colors.muted,
    })
    local makerCards: { UICard } = {}
    local makerLabels: { UILabel } = {}
    local makerNames: { string? } = {}
    local gridWidth = Layout.INSIDE_WIDTH - Layout.PICKER_DETAILS_WIDTH - Layout.COLUMN_GAP
    if Layout.HAS_ROOM_FOR_FILTERS then
        gridWidth -= Layout.FILTERS_WIDTH + Layout.COLUMN_GAP
    end
    local middle =
        UI.panel({ parent = body, gap = Layout.SMALL_GAP, width = gridWidth, grow = true })
    local groupLine = UI.label({
        parent = middle,
        text = "",
        role = "caption",
        height = Layout.GROUP_LINE_HEIGHT,
    })
    local empty = UI.panel({ parent = middle, gap = Layout.SMALL_GAP, visible = false })
    local emptyLine = UI.label({ parent = empty, text = "" })
    local clear = UI.button({ parent = empty, text = "Show everything again" })

    local request: Request? = nil
    local tabIndex = 1
    local maker: string? = nil
    local shown: { Entry } = {}
    local isOpen = false
    local lastQuery = ""
    local pointedEntry: Entry? = nil

    local details: PickerDetails.Details
    local summary: UILabel
    local grid: PickerGrid.Grid

    local function showDetails(entry: Entry?)
        pointedEntry = entry or pointedEntry
        details.show(if entry then entry.details else nil)
    end

    local function entryOf(item: PickerGrid.Item?): Entry?
        return item :: any
    end

    grid = PickerGrid.build(middle, gridWidth, {
        isOpen = function()
            return isOpen
        end,
        pick = function(item)
            local entry = entryOf(item)
            if entry and entry.canPick and request then
                request.pick(entry)
            else
                showDetails(entry)
            end
        end,
        favorite = function(item)
            local entry = entryOf(item)
            if entry and request then
                entry.isFavorite = not entry.isFavorite
                request.favorite(entry)
            end
        end,
        point = function(item)
            showDetails(entryOf(item))
        end,
        moved = function(first, last)
            local entry = shown[first]
            groupLine.text = if entry then entry.groupName else ""
            local note = if request then request.tabs[tabIndex].note else nil
            local where = if #shown > 0 then `{first} to {last} of {#shown}` else ""
            summary.text = if note then `{where}. {note}` else where
        end,
    })
    summary = UI.label({
        parent = middle,
        text = "",
        role = "small",
        color = UI.getTheme().colors.muted,
    })
    details = PickerDetails.build(body, function()
        local entry = pointedEntry
        if entry and entry.canPick and request then
            request.pick(entry)
        end
    end)

    local function matches(entry: Entry, query: string): boolean
        if maker and not table.find(entry.authors, maker) then
            return false
        end
        return query == "" or string.find(entry.search, query, 1, true) ~= nil
    end

    -- `isTyping` keeps the focus where it is, in the search field.
    local function refill(focusId: string?, isTyping: boolean?)
        local open = request
        if not open then
            return
        end
        local query = string.lower(header.search.text)
        lastQuery = header.search.text
        local tab = open.tabs[tabIndex]
        shown = {}
        for _, entry in open.entries do
            if tab.includes(entry) and matches(entry, query) then
                table.insert(shown, entry)
            end
        end
        table.sort(shown, sorter(header.sort.selected))
        local isEmpty = #shown == 0
        empty.visible = isEmpty
        local said = tab.empty
        emptyLine.text = if query ~= "" then `No {open.plural} match "{header.search.text}" here.`
            elseif type(said) == "function" then said()
            elseif said then said
            else `No {open.plural} here yet.`
        grid.show(shown :: any, focusId)
        if isEmpty then
            if not isTyping then
                clear:focus()
            end
            details.showNothing(emptyLine.text)
        elseif not focusId then
            showDetails(shown[1])
        end
    end

    Events.InputDeviceChanged:connect(function()
        if isOpen and #shown == 0 then
            refill(nil, true)
        end
    end)

    local function showTabs()
        local open = request
        if not open then
            return
        end
        for index, button in tabButtons do
            local tab = open.tabs[index]
            button.visible = tab ~= nil
            button.selected = index == tabIndex
            if tab then
                local count = 0
                for _, entry in open.entries do
                    count += if tab.includes(entry) then 1 else 0
                end
                button.text = `{tab.name}  {count}`
            end
        end
    end

    local function pickTab(index: number, focusId: string?)
        tabIndex = index
        showTabs()
        refill(focusId)
    end

    for index, button in tabButtons do
        button.pressed:connect(function()
            pickTab(index, nil)
        end)
    end

    local function pickMaker(position: number)
        maker = makerNames[position]
        for other, row in makerCards do
            row.selected = other == position
        end
        refill(nil)
    end

    local function showMakers(entries: { Entry })
        local makers = makersOf(entries)
        local rows = { { name = EVERYONE, count = #entries } }
        for index = 1, math.min(mostMakers, #makers) do
            table.insert(rows, makers[index])
        end
        local rowWidth = Layout.FILTERS_WIDTH - 2 * Layout.CARD_EDGE
        while #makerCards < #rows do
            local card = UI.card({ parent = filters, style = "quiet", width = rowWidth })
            local position = #makerCards + 1
            card.pressed:connect(function()
                pickMaker(position)
            end)
            table.insert(makerCards, card)
            table.insert(makerLabels, UI.label({ parent = card, text = "" }))
        end
        for index, card in makerCards do
            local row = rows[index]
            card.visible = row ~= nil
            card.selected = index == 1
            makerNames[index] = if row and index > 1 then row.name else nil
            local text = if row then `{row.name}  {row.count}` else ""
            makerLabels[index].text = UI.fit(text, rowWidth - 2 * Layout.COLUMN_GAP)
        end
    end

    local function open(asked: Request)
        request = asked
        maker = nil
        header.title.text = asked.title
        header.search.text = ""
        lastQuery = ""
        local isController = Input.lastDevice() == "controller"
        before.visible = isController
        after.visible = isController
        filters.visible = Layout.HAS_ROOM_FOR_FILTERS and #asked.entries > Layout.FILTERS_FROM
        showMakers(asked.entries)
        screen.visible = true
        isOpen = true
        pointedEntry = nil
        local chosen = asked.chosen
        local startTab = 1
        for index, tab in asked.tabs do
            local entry = nil
            for _, candidate in asked.entries do
                entry = if candidate.id == chosen then candidate else entry
            end
            if entry and tab.includes(entry) then
                startTab = index
                break
            end
        end
        pickTab(startTab, chosen)
        if not pointedEntry or pointedEntry.id ~= chosen then
            grid.focusFirst()
        end
    end

    local function close()
        screen.visible = false
        isOpen = false
        request = nil
        onClose()
    end

    header.back.pressed:connect(close)
    header.search.changed:connect(function()
        refill(nil, true)
    end)
    header.sort.changed:connect(function()
        refill(nil)
    end)
    clear.pressed:connect(function()
        header.search.text = ""
        pickMaker(1)
        local count = if request then #request.tabs else 1
        pickTab(count, nil)
        grid.focusFirst()
    end)

    return {
        screen = screen,
        open = open,
        close = close,
        isOpen = function()
            return isOpen
        end,
        stepTab = function(by)
            local count = if request then #request.tabs else 1
            pickTab((tabIndex - 1 + by) % count + 1, nil)
            if not grid.focusFirst() then
                tabButtons[tabIndex]:focus()
            end
        end,
        pageBy = grid.pageBy,
        scrollBy = grid.scrollBy,
        focusSearch = function()
            header.search:focus()
        end,
        typed = function(letter)
            if header.search.text ~= lastQuery then
                return
            end
            header.search.text ..= string.lower(letter)
            header.search:focus()
            refill(nil, true)
        end,
        favoritePointed = function()
            local entry = pointedEntry
            if entry and request then
                entry.isFavorite = not entry.isFavorite
                request.favorite(entry)
            end
        end,
        refresh = function()
            showTabs()
            refill(if pointedEntry then pointedEntry.id else nil)
        end,
        pointed = function()
            return pointedEntry
        end,
    }
end

return table.freeze({ build = build })
