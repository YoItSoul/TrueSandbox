--!strict

-- ============================================================
-- The scoreboard: sizes, and where each column goes
-- ============================================================
-- Sizes are pixels on a 1920 x 1080 screen, grown with the theme's
-- scale. The window never takes more than two thirds of the screen's
-- width or height (SCREEN_SHARE), so the game stays in view round it:
-- on a smaller screen it gets narrower, rows get shorter (never under
-- LEAST_ROW_HEIGHT), and the list scrolls sooner. The heading row and every player row work out their columns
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
local SCREEN_SHARE = 2 / 3
local LEAST_ROW_HEIGHT = 44
-- What the window holds over its list: the title, the line under it,
-- the headings, and its own padding, about.
local ABOVE_LIST = 200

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
    local screenWidth, screenHeight = UI.screenSize()
    local windowWidth = math.min(scaled(WINDOW_WIDTH, theme.scale), math.floor(screenWidth * SCREEN_SHARE))
    local shorter = math.min(1, screenHeight / 1080)
    local rowHeight = math.max(scaled(LEAST_ROW_HEIGHT, theme.scale), scaled(ROW_HEIGHT * shorter, theme.scale))
    local listRoom = math.floor(screenHeight * SCREEN_SHARE - scaled(ABOVE_LIST, theme.scale))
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
        rowHeight = rowHeight,
        listMostHeight = math.max(rowHeight, math.min(scaled(LIST_MOST_HEIGHT, theme.scale), listRoom)),
        listInset = listInset,
        edge = edge,
        gap = gap,
        nameWidth = x - edge,
        cells = cells,
    }
end

return table.freeze({ PING = PING, measure = measure })
