--!strict

-- ============================================================
-- The main menu: the map grid
-- ============================================================
-- Every map, in sections by the game mode it's made for (a map's
-- made_for), each with a caps heading and how many it holds:
--
--   SANDBOX 5
--   [Training Yard] [Skate Park] [Meadow] [Drill House]
--   [Warehouse]
--   TRAITOR 4
--   ...
--   OTHER 2
--
-- A map made for two modes shows in both. A tile is the map's
-- picture with its name under it, and a star for a favorite. The
-- picked map's tile is marked (selected). A map the picked mode
-- can't play on is dimmed, with the reason along its bottom ("No
-- hiding props"), so it never relies on color alone.
--
-- Sections and tiles are kept and shown again with new maps (a
-- "pool"), so searching never makes widgets over and over.
-- ============================================================

local Layout = require("./layout")
local Picture = require("./picture")

local STAR = "★"
local STAR_WIDTH = 18
-- The most tiles the grid shows, about two screenfuls: a tile is
-- six widgets, and a mod may have 2000. A search finds the rest, and
-- a line under the grid says so.
local MOST_TILES = 60
-- New tiles are made a few a frame, except the first screenful, so
-- there's something to see at once and no frame holds up the game.
-- It's only about when tiles appear, never what they do, so it goes
-- by frames (Events.Update).
local FIRST_TILES = 8
local NEW_TILES_A_FRAME = 6

export type TileShown = {
    map: MapDescriptor,
    look: Picture.Look,
    isFavorite: boolean,
    isPicked: boolean,
}

-- A section: its name, how many maps it holds in all, and the tiles
-- it shows (the grid's first MOST_TILES across every section).
export type MapGroup = {
    name: string,
    modeId: string?,
    total: number,
    tiles: { TileShown },
}

export type Handlers = {
    pick: (map: MapDescriptor, modeId: string?) -> (),
    point: (map: MapDescriptor?) -> (),
    favorite: (map: MapDescriptor) -> (),
}

export type MapGrid = {
    show: (groups: { MapGroup }) -> (),
    focusPicked: () -> boolean,
    pointed: () -> MapDescriptor?,
    leadRightTo: (target: UIWidget) -> (),
}

type Tile = {
    card: UICard,
    picture: UICanvas,
    name: UILabel,
    star: UILabel,
    shown: TileShown?,
    modeId: string?,
}

type Section = {
    holder: UIPanel,
    heading: UIPanel,
    title: UILabel,
    count: UILabel,
    grid: UIPanel,
    tiles: { Tile },
    wanted: { TileShown },
    modeId: string?,
}

local function nameWidth(): number
    return Layout.TILE_WIDTH - 2 * Layout.TEXT_EDGE - STAR_WIDTH
end

local function build(parent: UIScroll, handlers: Handlers): MapGrid
    local sections: { Section } = {}
    local pointedTile: Tile? = nil
    -- Sections go in a holder of their own, so the line about the rest
    -- stays after every one.
    local list = UI.panel({ parent = parent, gap = 0 })
    local restRow = UI.panel({ parent = parent, layout = "row", gap = 0, height = Layout.SECTION_HEADING, visible = false })
    UI.panel({ parent = restRow, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    local rest = UI.label({ parent = restRow, text = "", role = "small", verticalAlign = "center" })

    local function newTile(section: Section): Tile
        local card = UI.card({
            parent = section.grid,
            style = "tile",
            gap = 0,
            width = Layout.TILE_WIDTH,
            height = Layout.TILE_HEIGHT,
        })
        local picture = UI.canvas({
            parent = card,
            width = Layout.TILE_WIDTH,
            height = Layout.PICTURE_HEIGHT,
            draw = function() end,
        })
        local nameRow = UI.panel({ parent = card, layout = "row", gap = 0, height = Layout.NAME_ROW })
        UI.panel({ parent = nameRow, box = "none", width = Layout.TEXT_EDGE, height = 1 })
        local tile: Tile = {
            card = card,
            picture = picture,
            name = UI.label({ parent = nameRow, text = "", verticalAlign = "center", width = nameWidth(), height = Layout.NAME_ROW }),
            star = UI.label({
                parent = nameRow,
                text = STAR,
                color = UI.getTheme().colors.accent,
                align = "end",
                verticalAlign = "center",
                width = STAR_WIDTH,
                height = Layout.NAME_ROW,
            }),
            shown = nil,
            modeId = nil,
        }
        card.pressed:connect(function()
            local shown = tile.shown
            if shown then
                handlers.pick(shown.map, tile.modeId)
            end
        end)
        card.secondaryPressed:connect(function()
            local shown = tile.shown
            if shown then
                handlers.favorite(shown.map)
            end
        end)
        card.hoverChanged:connect(function(isPointing)
            local shown = tile.shown
            if isPointing and shown then
                pointedTile = tile
                handlers.point(shown.map)
            elseif pointedTile == tile then
                pointedTile = nil
                handlers.point(nil)
            end
        end)
        table.insert(section.tiles, tile)
        return tile
    end

    local function fill(tile: Tile, shown: TileShown, modeId: string?)
        local isNew = tile.shown == nil or tile.shown.map ~= shown.map or tile.shown.look.note ~= shown.look.note
        tile.shown = shown
        tile.modeId = modeId
        tile.name.text = UI.fit(shown.map.name, nameWidth(), { textSize = UI.getTheme().sizes.bodyText })
        tile.star.visible = shown.isFavorite
        tile.card.selected = shown.isPicked
        tile.card.visible = true
        if isNew then
            tile.picture.draw = Picture.drawing(shown.look)
        end
    end

    local function newSection(): Section
        local holder = UI.panel({ parent = list, gap = 0 })
        local heading = UI.panel({
            parent = holder,
            layout = "row",
            box = "panel",
            gap = Layout.SMALL_GAP,
            width = Layout.SECTION_WIDTH,
            height = Layout.SECTION_HEADING,
        })
        UI.panel({ parent = heading, box = "none", width = Layout.TEXT_EDGE - Layout.SMALL_GAP, height = 1 })
        local section: Section = {
            holder = holder,
            heading = heading,
            title = UI.label({ parent = heading, text = "", role = "label", verticalAlign = "center" }),
            count = UI.label({ parent = heading, text = "", role = "number", verticalAlign = "center" }),
            grid = UI.panel({ parent = holder, layout = "grid", columns = Layout.COLUMNS, gap = 0 }),
            tiles = {},
            wanted = {},
            modeId = nil,
        }
        table.insert(sections, section)
        return section
    end

    -- Right from the last tile in a row goes to `rightTarget` (the
    -- game panel), not up to the window's top bar.
    local rightTarget: UIWidget? = nil
    local function linkRowEnds(section: Section)
        for place, tile in section.tiles do
            local isRowEnd = place % Layout.COLUMNS == 0 or place == #section.wanted
            tile.card:setFocusNext("right", if isRowEnd then rightTarget else nil)
        end
    end

    -- Makes up to `budget` of the tiles still wanted, first section
    -- first; gives back how many it made.
    local function make(budget: number): number
        local made = 0
        for _, section in sections do
            local before = made
            while #section.tiles < #section.wanted and made < budget do
                local place = #section.tiles + 1
                fill(newTile(section), section.wanted[place], section.modeId)
                made += 1
            end
            if made > before then
                linkRowEnds(section)
            end
        end
        return made
    end

    local making: Connection? = nil

    local function show(groups: { MapGroup })
        local budget = MOST_TILES
        local total = 0
        for _, group in groups do
            total += group.total
        end
        restRow.visible = total > MOST_TILES
        rest.text = `Showing {MOST_TILES} of {total} maps. Search to find the rest.`
        for index, group in groups do
            local section = sections[index] or newSection()
            section.holder.visible = true
            section.title.text = group.name
            section.count.text = tostring(group.total)
            local shownCount = math.min(#group.tiles, budget)
            budget -= shownCount
            section.wanted = { table.unpack(group.tiles, 1, shownCount) }
            section.modeId = group.modeId
            for place = 1, math.min(shownCount, #section.tiles) do
                fill(section.tiles[place], group.tiles[place], group.modeId)
            end
            for place = shownCount + 1, #section.tiles do
                section.tiles[place].card.visible = false
                section.tiles[place].shown = nil
            end
        end
        for index = #groups + 1, #sections do
            sections[index].holder.visible = false
            sections[index].wanted = {}
        end
        for _, section in sections do
            linkRowEnds(section)
        end
        make(FIRST_TILES)
        if not making then
            making = Events.Update:connect(function()
                if make(NEW_TILES_A_FRAME) == 0 and making then
                    making:disconnect()
                    making = nil
                end
            end)
        end
    end

    -- The keyboard goes to the picked map's first tile, or the first
    -- tile there is.
    local function shownTiles(): { Tile }
        local list: { Tile } = {}
        for _, section in sections do
            for _, tile in section.tiles do
                if section.holder.visible and tile.shown and tile.card.visible then
                    table.insert(list, tile)
                end
            end
        end
        return list
    end

    local function focusPicked(): boolean
        local tiles = shownTiles()
        for _, tile in tiles do
            if tile.shown and tile.shown.isPicked then
                tile.card:focus()
                return true
            end
        end
        local first = tiles[1]
        if first then
            first.card:focus()
            return true
        end
        return false
    end

    Layout.onRefresh(function()
        for _, section in sections do
            section.heading.width = Layout.SECTION_WIDTH
            section.grid.columns = Layout.COLUMNS
            linkRowEnds(section)
            for _, tile in section.tiles do
                tile.card.width = Layout.TILE_WIDTH
                tile.card.height = Layout.TILE_HEIGHT
                tile.picture.width = Layout.TILE_WIDTH
                tile.picture.height = Layout.PICTURE_HEIGHT
                tile.name.width = nameWidth()
            end
        end
    end)

    return {
        show = show,
        focusPicked = focusPicked,
        pointed = function()
            local tile = pointedTile
            return if tile and tile.shown then tile.shown.map else nil
        end,
        leadRightTo = function(target)
            rightTarget = target
            for _, section in sections do
                linkRowEnds(section)
            end
        end,
    }
end

return table.freeze({ build = build, MOST_TILES = MOST_TILES })
