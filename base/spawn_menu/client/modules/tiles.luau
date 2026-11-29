--!strict

-- ============================================================
-- The spawn menu: the grid of tiles
-- ============================================================
-- Five tiles across (tile.luau makes one), in a grid that fills
-- again on every tab, search, side-list pick, and page. It shows
-- one page at a time (pager.luau), so it never has more than 100
-- tiles, however many things a server lists.
--
-- Tiles are kept and reused: a "pool". Making a widget costs more
-- than changing one (all told, a new label about 0.08 ms and a new
-- text for one about 0.03 ms: see "Big interfaces" on the UI
-- page), a tile is five to seven widgets, and a part that doesn't
-- change costs nothing. So a refill doesn't destroy anything. Tile
-- 1 shows the first thing, tile 2 the second, and so on, and the
-- tiles past the end hide. A new tile is only made when a page
-- needs more than the grid has ever shown, so after the first few
-- refills there's nothing left to make.
--
-- New tiles are made a few a frame, starting with the next one.
-- The tiles the grid already has change at once, and they're the
-- first ones, the ones you see; new ones only ever go on the end,
-- below them. A tile takes about half a millisecond to make, all
-- told, so 60 new tiles made in one frame would make it 30 ms
-- longer; five a frame add about 2.5 ms. Only an empty grid on
-- screen makes a screenful at once, so there's something to see.
-- This is only about when tiles appear, never what they do, so
-- it's fine that it goes by frames (Events.Update) rather than
-- time.
--
-- To do the same in your own list: keep a table of rows, let each
-- row's handlers ask the row what it shows now (here,
-- `tile.entry`), and on a refill change the rows you have, make
-- one only when you run out, and hide the rest.
-- ============================================================

local Catalog = require("./catalog")
local Layout = require("./layout")
local Memory = require("./memory")
local Tile = require("./tile")

-- Three rows: about what shows before you scroll.
local TILES_YOU_SEE = 15
local NEW_TILES_A_FRAME = 5

export type Handlers = Tile.Handlers

export type Tiles = {
    show: (entries: { Catalog.Entry }, memory: Memory.Memory) -> (),
    focusFirst: () -> (),
}

-- A tile's sizes and colors come from the theme, so when the
-- player picks another look or text size in Options, the next
-- refill starts the pool again with tiles made for it.
local function lookOf(): string
    local theme = UI.getTheme()
    return `{theme.style} {theme.scale}`
end

-- `isShown` says whether the menu is on screen.
local function build(parent: UIParent, handlers: Handlers, isShown: () -> boolean): Tiles
    local grid = UI.panel({
        parent = parent,
        layout = "grid",
        columns = Layout.GRID_COLUMNS,
        gap = Layout.GRID_GAP,
    })
    Layout.onRefresh(function()
        grid.columns = Layout.GRID_COLUMNS
        grid.gap = Layout.GRID_GAP
    end)
    local pool: { Tile.Tile } = {}
    local poolLook = lookOf()
    -- What the grid shows now, and the frame-by-frame maker while
    -- it still needs tiles.
    local wanted: { Catalog.Entry } = {}
    local wantedCount = 0
    local wantedMemory = Memory.current()
    local making: Connection? = nil

    local function startAgainIfTheLookChanged()
        local look = lookOf()
        if look == poolLook then
            return
        end
        poolLook = look
        for _, tile in pool do
            tile.card:destroy()
        end
        table.clear(pool)
    end

    local function make(count: number)
        local last = math.min(wantedCount, #pool + count)
        for index = #pool + 1, last do
            local tile = Tile.new(grid, index, handlers)
            table.insert(pool, tile)
            Tile.fill(tile, wanted[index], wantedMemory, handlers)
        end
        if #pool >= wantedCount and making then
            making:disconnect()
            making = nil
        end
    end

    -- `entries` is one page: pager.luau keeps it to 100.
    local function show(entries: { Catalog.Entry }, memory: Memory.Memory)
        startAgainIfTheLookChanged()
        wanted = entries
        wantedCount = #entries
        wantedMemory = memory
        for index, tile in pool do
            if index <= wantedCount then
                Tile.fill(tile, entries[index], memory, handlers)
            else
                Tile.hide(tile, handlers)
            end
        end
        if isShown() and #pool < TILES_YOU_SEE then
            make(TILES_YOU_SEE - #pool)
        end
        if #pool < wantedCount and not making then
            making = Events.Update:connect(function()
                make(NEW_TILES_A_FRAME)
            end)
        end
    end

    -- After a page turns, the first tile takes the keyboard. The
    -- scroll keeps what has the keyboard in view, so this also takes
    -- the grid back to the top of the new page. After a click, the
    -- game keeps the focus ring hidden, so the mouse sees no ring.
    local function focusFirst()
        local first = pool[1]
        if first and first.entry then
            first.card:focus()
        end
    end

    return { show = show, focusFirst = focusFirst }
end

return table.freeze({ build = build })
