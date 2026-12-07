--!strict

-- ============================================================
-- The spawn menu: the picture grid
-- ============================================================
-- One continuous grid of 72-pixel pictures with a line between
-- them, in sections: a heading row (the section's name in caps and
-- how many things it holds), then its tiles. By category, or by mod
-- when a category is picked (spawn_menu.luau says which). A tile is
-- only its picture; the thing's name shows in a small label under
-- the tile you point at, or move onto with the arrow keys or the
-- d-pad, and nowhere else.
--
-- The grid shows a page at a time (pager.luau), so it never has
-- more than 100 tiles, however many things a server lists. Widgets
-- are kept and reused, a "pool": making a widget costs more than
-- changing one (a new label about 0.08 ms, a new text for one about
-- 0.03 ms: see "Big interfaces" on the UI page). Section 1 shows
-- the first group, section 2 the second, and so on; each keeps its
-- tiles, shows them again with new things, and hides the ones past
-- the end. New tiles are made a few a frame (a tile takes about
-- half a millisecond all told), except the first screenful, so
-- there's something to see. This is only about when tiles appear,
-- never what they do, so it goes by frames (Events.Update).
-- ============================================================

local Catalog = require("./catalog")
local Layout = require("./layout")

local NEW_TILES_A_FRAME = 6
local TILES_YOU_SEE = 60
local PICTURE_INSET = 5 -- pixels between a picture and its tile's edge

export type Handlers = {
    pick: (Catalog.Entry) -> (),
    point: (Catalog.Entry?) -> (),
    select: (Catalog.Entry) -> (),
}

-- One section's things: its name, how many it holds in the whole
-- list (not only on this page), and the ones on this page.
export type Group = { name: string, total: number, entries: { Catalog.Entry } }

export type Grid = {
    show: (groups: { Group }) -> (),
    focusFirst: () -> (),
}

type Tile = {
    card: UICard,
    picture: UIImage?,
    initials: UILabel?,
    entry: Catalog.Entry?,
    isPointed: boolean,
    isDressed: boolean,
    section: number,
    place: number,
}

type Section = {
    holder: UIPanel,
    heading: UIPanel,
    title: UILabel,
    count: UILabel,
    tiles: UIPanel,
    pool: { Tile },
    wanted: { Catalog.Entry },
}

local function initialsOf(name: string): string
    local letters = ""
    for word in string.gmatch(name, "%a+") do
        letters ..= string.upper(string.sub(word, 1, 1))
    end
    return string.sub(letters, 1, 2)
end

-- Room each side of the name under a tile, on top of the accent box's own.
local NAME_SIDES = 4

local function build(parent: UIScroll, handlers: Handlers, isShown: () -> boolean): Grid
    local sections: { Section } = {}
    local making: Connection? = nil
    -- The sections go in a holder of their own, made first, so
    -- whatever comes after it in the scroll (the page buttons) stays
    -- after every section.
    local list = UI.panel({ parent = parent, gap = 0 })

    -- The name under the tile you're on: one label for the whole
    -- grid, above everything (level "popup"), that lets the pointer
    -- through.
    -- The accent box keeps only a few pixels round its words, so a
    -- filler at each end keeps the name NAME_SIDES from its sides.
    local nameBox = UI.panel({
        anchor = "top_left",
        box = "accent",
        level = "popup",
        layout = "row",
        gap = 0,
        clickThrough = true,
        visible = false,
    })
    UI.panel({ parent = nameBox, box = "none", width = NAME_SIDES, height = 1 })
    local nameLabel = UI.label({ parent = nameBox, text = "", role = "small" })
    UI.panel({ parent = nameBox, box = "none", width = NAME_SIDES, height = 1 })

    -- Where tile `place` of section `index` is on screen: below every
    -- section before it, under its own heading, less how far the grid
    -- is scrolled.
    local function tileTop(index: number, place: number): number
        local y = 0
        for before = 1, index - 1 do
            local section = sections[before]
            if section.holder.visible then
                local rows = math.ceil(#section.wanted / Layout.GRID_COLUMNS)
                y += Layout.SECTION_HEADING + rows * Layout.TILE_STEP
            end
        end
        local row = math.floor((place - 1) / Layout.GRID_COLUMNS)
        return Layout.GRID_TOP + y + Layout.SECTION_HEADING + row * Layout.TILE_STEP - parent.scrollTop
    end

    -- The tile the name shows for. A tile the pointer leaves hides the
    -- name only if it's still that tile's: moving from one tile to the
    -- next can tell the new tile first.
    local named: Tile? = nil

    local function showName(tile: Tile?)
        local entry = if tile then tile.entry else nil
        named = if entry then tile else nil
        if not tile or not entry then
            nameBox.visible = false
            return
        end
        local column = (tile.place - 1) % Layout.GRID_COLUMNS
        nameLabel.text = entry.name
        nameBox.offset = {
            x = Layout.GRID_LEFT + column * Layout.TILE_STEP,
            y = tileTop(tile.section, tile.place) + Layout.TILE_CARD,
        }
        nameBox.visible = true
    end

    local function newTile(section: Section, index: number, place: number): Tile
        local card = UI.card({
            parent = section.tiles,
            style = "tile",
            width = Layout.TILE_CARD,
            height = Layout.TILE_CARD,
        })
        local tile: Tile = {
            card = card,
            picture = nil,
            initials = nil,
            entry = nil,
            isPointed = false,
            isDressed = false,
            section = index,
            place = place,
        }
        card.pressed:connect(function()
            if tile.entry then
                handlers.pick(tile.entry)
            end
        end)
        card.secondaryPressed:connect(function()
            if tile.entry then
                handlers.select(tile.entry)
            end
        end)
        card.hoverChanged:connect(function(isPointing)
            tile.isPointed = isPointing
            if isPointing then
                handlers.point(tile.entry)
                showName(tile)
            elseif named == tile then
                handlers.point(nil)
                showName(nil)
            end
        end)
        return tile
    end

    -- A picture of the model, wearing the parts the item gives it;
    -- a thing with no model shows its initials instead.
    local function fill(tile: Tile, entry: Catalog.Entry)
        local isNew = tile.entry ~= entry
        tile.entry = entry
        local inside = Layout.TILE - 2 * PICTURE_INSET
        if entry.model then
            local picture = tile.picture or UI.image({ parent = tile.card, width = inside, height = inside })
            tile.picture = picture
            picture.model = entry.model
            local isDressed = entry.item.parts ~= nil or entry.item.partColors ~= nil
            if isDressed or tile.isDressed then
                picture.parts = entry.item.parts or {}
                picture.partColors = entry.item.partColors or {}
                tile.isDressed = isDressed
            end
            picture.visible = true
            if tile.initials then
                tile.initials.visible = false
            end
        else
            local label = tile.initials
                or UI.label({
                    parent = tile.card,
                    text = "",
                    role = "heading",
                    align = "center",
                    verticalAlign = "center",
                    width = inside,
                    height = inside,
                })
            tile.initials = label
            label.text = initialsOf(entry.name)
            label.visible = true
            if tile.picture then
                tile.picture.visible = false
            end
        end
        tile.card.visible = true
        if isNew and tile.isPointed then
            handlers.point(entry)
            showName(tile)
        end
    end

    local function hide(tile: Tile)
        tile.card.visible = false
        if tile.isPointed and tile.entry then
            handlers.point(nil)
            showName(nil)
        end
        tile.entry = nil
    end

    local function newSection(index: number): Section
        local holder = UI.panel({ parent = list, gap = 0 })
        local top = UI.panel({
            parent = holder,
            layout = "row",
            box = "panel",
            gap = Layout.GAP,
            width = Layout.SECTION_WIDTH,
            height = Layout.SECTION_HEADING,
        })
        local section: Section = {
            holder = holder,
            heading = top,
            title = UI.label({ parent = top, text = "", role = "label", verticalAlign = "center" }),
            count = UI.label({ parent = top, text = "", role = "number", verticalAlign = "center" }),
            tiles = UI.panel({ parent = holder, layout = "grid", columns = Layout.GRID_COLUMNS, gap = 0 }),
            pool = {},
            wanted = {},
        }
        table.insert(sections, section)
        return section
    end

    -- Makes up to `budget` of the tiles still wanted, first section
    -- first; gives back how many it made.
    local function make(budget: number): number
        local made = 0
        for index, section in sections do
            while #section.pool < #section.wanted and made < budget do
                local place = #section.pool + 1
                local tile = newTile(section, index, place)
                table.insert(section.pool, tile)
                fill(tile, section.wanted[place])
                made += 1
            end
        end
        return made
    end

    local function show(groups: { Group })
        nameBox.visible = false
        for index, group in groups do
            local section = sections[index] or newSection(index)
            section.holder.visible = true
            section.title.text = group.name
            section.count.text = tostring(group.total)
            section.wanted = group.entries
            for place, tile in section.pool do
                if place <= #group.entries then
                    fill(tile, group.entries[place])
                else
                    hide(tile)
                end
            end
        end
        for index = #groups + 1, #sections do
            local section = sections[index]
            section.holder.visible = false
            section.wanted = {}
            for _, tile in section.pool do
                hide(tile)
            end
        end
        if isShown() then
            make(TILES_YOU_SEE)
        end
        if not making then
            making = Events.Update:connect(function()
                if make(NEW_TILES_A_FRAME) == 0 and making then
                    making:disconnect()
                    making = nil
                end
            end)
        end
    end

    -- After a page turns, the first tile takes the keyboard, which
    -- also scrolls back to the top.
    local function focusFirst()
        local first = sections[1]
        local tile = if first then first.pool[1] else nil
        if tile and tile.entry then
            tile.card:focus()
        end
    end

    Layout.onRefresh(function()
        for _, section in sections do
            section.tiles.columns = Layout.GRID_COLUMNS
            section.heading.width = Layout.SECTION_WIDTH
        end
    end)
    parent.scrolled:connect(function()
        nameBox.visible = false
    end)

    return { show = show, focusFirst = focusFirst }
end

return table.freeze({ build = build })
