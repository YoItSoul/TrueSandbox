--!strict

-- ============================================================
-- The scoreboard: sizes, and where each column goes
-- ============================================================
-- Sizes are pixels on a 1920 x 1080 screen, grown with the theme's
-- scale. The heading row and every player row work out their columns
-- here, so names and numbers always line up under their headings.
--
-- A row is: some room, the name (with its picture and tags), then
-- each column from left to right, then some room. Columns have fixed
-- widths, so numbers line up down the list; the name gets what's left.
-- Ping is narrower: its bars and number need less room.
--
-- The rows sit in a scroll, which keeps room for the focus ring
-- inside each edge (listInset) and gives its scroll bar
-- SCROLL_BAR_ROOM, so the headings above move in by listInset too.
-- ============================================================

local WINDOW_WIDTH = 1320
local ROW_HEIGHT = 60
local LIST_MOST_HEIGHT = 744
local COLUMN_WIDTH = 170
local PING_COLUMN_WIDTH = 140
local PING = "scoreboard:ping"
local SCROLL_BAR_ROOM = 16

export type Column = {
    label: string,
    value: string,
    width: number?,
    max: number?,
    help: string?,
}

export type Cell = { x: number, width: number }

export type Geometry = {
    windowWidth: number,
    rowWidth: number,
    rowHeight: number,
    listMostHeight: number,
    listInset: number,
    edge: number,
    gap: number,
    nameWidth: number,
    cells: { Cell },
}

local function scaled(pixels: number, scale: number): number
    return math.floor(pixels * scale + 0.5)
end

-- Where everything goes for these columns, at the theme's size.
local function measure(columns: { Column }, theme: UITheme): Geometry
    local sizes = theme.sizes
    local windowWidth = scaled(WINDOW_WIDTH, theme.scale)
    local listInset = sizes.focusRing + sizes.focusGap
    local rowWidth = windowWidth
        - 2 * sizes.gapHuge
        - scaled(SCROLL_BAR_ROOM, theme.scale)
        - 2 * listInset
    local edge, gap = sizes.gapLarge, sizes.gapLarge
    local cells: { Cell } = {}
    local x = rowWidth - edge
    for index = #columns, 1, -1 do
        local column = columns[index]
        local usual = if column.value == PING then PING_COLUMN_WIDTH else COLUMN_WIDTH
        local width = scaled(column.width or usual, theme.scale)
        x -= width
        cells[index] = { x = x, width = width }
        x -= gap
    end
    return {
        windowWidth = windowWidth,
        rowWidth = rowWidth,
        rowHeight = scaled(ROW_HEIGHT, theme.scale),
        listMostHeight = scaled(LIST_MOST_HEIGHT, theme.scale),
        listInset = listInset,
        edge = edge,
        gap = gap,
        nameWidth = x - edge,
        cells = cells,
    }
end

return table.freeze({ PING = PING, measure = measure })
