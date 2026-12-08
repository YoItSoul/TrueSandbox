--!strict

-- ============================================================
-- The spawn menu: pictures drawn ahead
-- ============================================================
-- A tile's picture is drawn the first time an image asks for its
-- model, and the game keeps it after that (in memory, and on disk
-- for the next game). Hidden images ask too. So one hidden image
-- walks through every thing on every tab, a model a frame, and by
-- the time you open a tab its pictures are drawn instead of
-- popping in one by one. It goes tab by tab in the order the tabs
-- show, and in each tab in the order the grid shows them (by
-- category, then by name). A picture the game already keeps costs
-- nothing to ask for again, so walking the whole list again after
-- it changes only draws what's new.
--
-- This is only about when pictures get drawn, never what anything
-- does, so it goes by frames (Events.Update).
-- ============================================================

local Catalog = require("./catalog")
local Memory = require("./memory")

export type PicturesAhead = {
    walk: (entries: { Catalog.Entry }, tabs: { string }) -> (),
}

local NO_PARTS: { [string]: string } = {}
local NO_COLORS: { [string]: Color } = {}

local function byCategoryThenName(first: Catalog.Entry, second: Catalog.Entry): boolean
    if first.category ~= second.category then
        return first.category < second.category
    end
    return first.name < second.name
end

-- The things with a picture, in the order you'd come to them, each
-- model (and set of parts worn) once.
local function inShownOrder(entries: { Catalog.Entry }, tabs: { string }): { Catalog.Entry }
    local order = {}
    local isAsked: { [string]: boolean } = {}
    for _, tab in tabs do
        local onTab = Catalog.show(entries, tab, { section = "all" }, "", Memory.current())
        table.sort(onTab, byCategoryThenName)
        for _, entry in onTab do
            -- A thing that wears parts has its own picture.
            local isDressed = entry.item.parts ~= nil or entry.item.partColors ~= nil
            local key = if isDressed then entry.id else entry.model or ""
            if entry.model and not isAsked[key] then
                isAsked[key] = true
                table.insert(order, entry)
            end
        end
    end
    return order
end

local function build(parent: UIPanel): PicturesAhead
    local asker = UI.image({ parent = parent, width = 1, height = 1 })
    asker.visible = false
    local walking: Connection? = nil

    local function stop()
        if walking then
            walking:disconnect()
            walking = nil
        end
    end

    local function walk(entries: { Catalog.Entry }, tabs: { string })
        stop()
        local order = inShownOrder(entries, tabs)
        local at = 0
        walking = Events.Update:connect(function()
            at += 1
            local entry = order[at]
            if not entry then
                stop()
                return
            end
            asker.parts = entry.item.parts or NO_PARTS
            asker.partColors = entry.item.partColors or NO_COLORS
            asker.model = entry.model :: string
        end)
    end

    return { walk = walk }
end

return table.freeze({
    build = build,
})
