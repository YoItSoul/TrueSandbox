--!strict

-- ============================================================
-- The main menu: where things sit
-- ============================================================
-- Every size in the menu, in pixels on a 1920 x 1080 screen. The
-- player's "Text and menu size" setting makes everything bigger, so
-- the screen holds fewer of those pixels (1280 x 720 at 150%): the
-- menu fits itself to that, and the grids drop columns instead of
-- shrinking the text. Spaces come from the game's theme
-- (UI.getTheme().sizes):
--
--   the top bar      True Sandbox, the pages, Mods, Settings...
--   the page         Play: your next game and Play again
--                    Find a server, or Join a game
--   the hint bar     what each key does here, and what's loading
--
-- A picker (a map or a game mode) covers the page and the top
-- bar, and keeps the hint bar.
-- ============================================================

local Screen = require("./screen")

local theme = UI.getTheme()
local sizes = theme.sizes
local scale = theme.scale

local function scaled(pixels: number): number
    return math.floor(pixels * scale + 0.5)
end

local SCREEN_WIDTH, SCREEN_HEIGHT = Screen.size()
local EDGE = sizes.gapGiant
local INSIDE_WIDTH = SCREEN_WIDTH - 2 * EDGE
local RING_ROOM = sizes.focusRing + sizes.focusGap
local SCROLL_BAR_ROOM = sizes.gapMedium
local LIST_ROOM = SCROLL_BAR_ROOM + 2 * RING_ROOM
local CARD_EDGE = sizes.gapMedium
local TILE_EDGE = sizes.gapTiny

local TOP_BAR_HEIGHT = sizes.control + 2 * sizes.gapMedium
local HINT_BAR_HEIGHT = sizes.control
local BODY_TOP = TOP_BAR_HEIGHT + sizes.gapLarge
local BODY_HEIGHT = SCREEN_HEIGHT - BODY_TOP - HINT_BAR_HEIGHT - sizes.gapLarge

-- ============================================================
-- Play: three tiles, Play under them, and Play again beside
-- ============================================================
-- At the usual size the Play again list sits on the right. When
-- three tiles beside it would be too narrow for their names, it
-- goes under Play instead, and when even three tiles across are
-- too narrow, the tiles go two across.

local PLAY_AGAIN_WIDTH = scaled(440)
local LEAST_TILE_WIDTH = scaled(380)
local TILES_GAP = sizes.gapLarge

local function tilesAcross(width: number): number
    return math.clamp(math.floor((width + TILES_GAP) / (LEAST_TILE_WIDTH + TILES_GAP)), 1, 3)
end

-- Play scrolls when it's taller than the screen, so it keeps room
-- for the scroll's bar and focus ring.
local HOME_WIDTH = INSIDE_WIDTH - LIST_ROOM
local besideWidth = HOME_WIDTH - PLAY_AGAIN_WIDTH - sizes.gapHuge
local isPlayAgainBeside = tilesAcross(besideWidth) == 3
local TILES_WIDTH = if isPlayAgainBeside then besideWidth else HOME_WIDTH
local TILE_COLUMNS = tilesAcross(TILES_WIDTH)
local TILE_WIDTH = math.floor((TILES_WIDTH - (TILE_COLUMNS - 1) * TILES_GAP) / TILE_COLUMNS)
local TILE_INSIDE = TILE_WIDTH - 2 * CARD_EDGE
local TILE_PICTURE_HEIGHT = math.floor(TILE_INSIDE * 9 / 16)
-- A line of small text with the room a label keeps between lines, so
-- a tile whose description takes all three lines is no taller than
-- the other: the caption, three lines about it, and how to change it.
local SMALL_LINE = math.ceil(sizes.smallText * 1.6)
local TILE_CARD_HEIGHT = 2 * CARD_EDGE
    + TILE_PICTURE_HEIGHT
    + 4 * sizes.gapTiny
    + math.ceil(sizes.headingText * 1.36)
    + 5 * SMALL_LINE

-- ============================================================
-- A picker: filters, a grid of tiles, and the picked one's details
-- ============================================================
-- The grid makes only the tiles that fit (GRID_ROWS x
-- GRID_COLUMNS) and changes what they show as it moves. The
-- filter column only shows when there are more than FILTERS_FROM
-- things to pick from.

local FILTERS_WIDTH = scaled(300)
local PICKER_DETAILS_WIDTH = math.min(scaled(440), math.floor(INSIDE_WIDTH * 0.3))
local GRID_GAP = sizes.gapMedium
local LEAST_GRID_TILE = scaled(176)
local PICKER_HEADER_HEIGHT = sizes.control
local PICKER_TABS_HEIGHT = sizes.control
local GROUP_LINE_HEIGHT = math.ceil(sizes.smallText * 1.4)
local SUMMARY_HEIGHT = math.ceil(sizes.smallText * 1.4)
local GRID_TOP_GAP = sizes.gapMedium
local GRID_HEIGHT = SCREEN_HEIGHT
    - EDGE
    - 2 * sizes.gapHuge
    - PICKER_HEADER_HEIGHT
    - PICKER_TABS_HEIGHT
    - 2 * sizes.gapMedium
    - GROUP_LINE_HEIGHT
    - SUMMARY_HEIGHT
    - 2 * sizes.gapSmall
    - HINT_BAR_HEIGHT
    - sizes.gapLarge
local NAME_LINES = 2
local PICKER_PICTURE_SHAPE = 3 / 4
local NAME_LINE_HEIGHT = math.ceil(sizes.bodyText * 1.36)
-- The line under a tile's name, like "✓ Works", so it never covers the picture.
local MARK_LINE_HEIGHT = math.ceil(sizes.smallText * 1.36)

-- How many tiles go across and down in a grid this wide.
local function gridShape(width: number): (number, number, number)
    local columns = math.max(1, math.floor((width + GRID_GAP) / (LEAST_GRID_TILE + GRID_GAP)))
    local tileWidth = math.floor((width - (columns - 1) * GRID_GAP) / columns)
    local pictureHeight = math.floor((tileWidth - 2 * TILE_EDGE) * PICKER_PICTURE_SHAPE)
    local tileHeight = pictureHeight
        + NAME_LINES * NAME_LINE_HEIGHT
        + MARK_LINE_HEIGHT
        + 2 * TILE_EDGE
        + 2 * sizes.gapTiny
    local rows = math.max(1, math.floor((GRID_HEIGHT + GRID_GAP) / (tileHeight + GRID_GAP)))
    return columns, rows, tileWidth
end

-- ============================================================
-- Find a server: search, filters and buttons, sorting and
-- switches, the Every server and Favorites tabs, the list, and the
-- picked server's details. Each server row is one line: a star for
-- a favorite, the name, what it plays and its tags, then the
-- numbers.
-- ============================================================

local PAGE_WIDTH = INSIDE_WIDTH - 2 * sizes.gapHuge
local SEARCH_WIDTH = 264
local MODE_FILTER_WIDTH = 300
local TAG_FILTER_WIDTH = 220
local REFRESH_WIDTH = 150
local VIEW_TABS_WIDTH = 380
local QUIET_CARD_SIDES = 2 * sizes.gapLarge
local SERVER_ROW_WIDTH = PAGE_WIDTH - LIST_ROOM
local SERVER_STAR_WIDTH = 24
local SERVER_TITLE_WIDTH = 330
local SERVER_LINE_WIDTH = 300
local SERVER_ROW_HEIGHT = 62
local SERVER_ROWS_SHOWN = 7

return table.freeze({
    SCREEN_WIDTH = SCREEN_WIDTH,
    SCREEN_HEIGHT = SCREEN_HEIGHT,
    EDGE = EDGE,
    INSIDE_WIDTH = INSIDE_WIDTH,
    GAP = sizes.gapMedium,
    SMALL_GAP = sizes.gapSmall,
    TINY_GAP = sizes.gapTiny,
    COLUMN_GAP = sizes.gapLarge,
    BIG_GAP = sizes.gapHuge,
    ROW_HEIGHT = sizes.control,
    RING_ROOM = RING_ROOM,
    LIST_ROOM = LIST_ROOM,
    CARD_EDGE = CARD_EDGE,
    TILE_EDGE = TILE_EDGE,
    NAME_LINES = NAME_LINES,
    NAME_LINE_HEIGHT = NAME_LINE_HEIGHT,
    MARK_LINE_HEIGHT = MARK_LINE_HEIGHT,
    scaled = scaled,

    TOP_BAR_HEIGHT = TOP_BAR_HEIGHT,
    HINT_BAR_HEIGHT = HINT_BAR_HEIGHT,
    BODY_TOP = BODY_TOP,
    BODY_HEIGHT = BODY_HEIGHT,

    IS_PLAY_AGAIN_BESIDE = isPlayAgainBeside,
    HOME_WIDTH = HOME_WIDTH,
    IS_SHORT = SCREEN_HEIGHT < 900,
    SIDE_PLAY_WIDTH = scaled(300),
    PLAY_AGAIN_WIDTH = if isPlayAgainBeside then PLAY_AGAIN_WIDTH else HOME_WIDTH,
    TILES_WIDTH = TILES_WIDTH,
    TILE_COLUMNS = TILE_COLUMNS,
    TILES_GAP = TILES_GAP,
    TILE_WIDTH = TILE_WIDTH,
    TILE_INSIDE = TILE_INSIDE,
    TILE_PICTURE_HEIGHT = TILE_PICTURE_HEIGHT,
    TILE_CARD_HEIGHT = TILE_CARD_HEIGHT,
    RECENT_PICTURE_WIDTH = scaled(104),
    RECENT_PICTURE_HEIGHT = scaled(58),

    FILTERS_WIDTH = FILTERS_WIDTH,
    FILTERS_FROM = 40,
    HAS_ROOM_FOR_FILTERS = INSIDE_WIDTH - PICKER_DETAILS_WIDTH - FILTERS_WIDTH - 2 * sizes.gapLarge
        >= 3 * LEAST_GRID_TILE + 2 * GRID_GAP,
    PICKER_DETAILS_WIDTH = PICKER_DETAILS_WIDTH,
    PICKER_DETAILS_INSIDE = PICKER_DETAILS_WIDTH - 2 * CARD_EDGE,
    GRID_GAP = GRID_GAP,
    GRID_HEIGHT = GRID_HEIGHT,
    GRID_TOP_GAP = GRID_TOP_GAP,
    GROUP_LINE_HEIGHT = GROUP_LINE_HEIGHT,
    SUMMARY_HEIGHT = SUMMARY_HEIGHT,
    PICKER_HEADER_HEIGHT = PICKER_HEADER_HEIGHT,
    PICKER_SEARCH_WIDTH = math.min(scaled(420), math.floor(INSIDE_WIDTH * 0.22)),
    PICKER_SORT_WIDTH = math.min(scaled(300), math.floor(INSIDE_WIDTH * 0.17)),
    gridShape = gridShape,
    PICKER_PICTURE_SHAPE = PICKER_PICTURE_SHAPE,

    -- Find a server and Join a game fill a window under the top bar.
    PAGE_WIDTH = PAGE_WIDTH,
    PAGE_HEIGHT = BODY_HEIGHT,
    NAME_WIDTH = 160,
    JOIN_WIDTH = 800,
    SEARCH_WIDTH = SEARCH_WIDTH,
    MODE_FILTER_WIDTH = MODE_FILTER_WIDTH,
    TAG_FILTER_WIDTH = TAG_FILTER_WIDTH,
    REFRESH_WIDTH = REFRESH_WIDTH,
    SORT_WIDTH = 376,
    QUICK_JOIN_WIDTH = PAGE_WIDTH
        - SEARCH_WIDTH
        - MODE_FILTER_WIDTH
        - TAG_FILTER_WIDTH
        - REFRESH_WIDTH
        - 4 * sizes.gapMedium,
    VIEW_TABS_WIDTH = VIEW_TABS_WIDTH,
    STATUS_WIDTH = PAGE_WIDTH - VIEW_TABS_WIDTH - sizes.gapLarge,
    SERVER_ROW_WIDTH = SERVER_ROW_WIDTH,
    SERVER_ROW_HEIGHT = SERVER_ROW_HEIGHT,
    SERVER_STAR_WIDTH = SERVER_STAR_WIDTH,
    SERVER_TITLE_WIDTH = SERVER_TITLE_WIDTH,
    SERVER_LINE_WIDTH = SERVER_LINE_WIDTH,
    SERVER_STATS_WIDTH = SERVER_ROW_WIDTH
        - QUIET_CARD_SIDES
        - SERVER_STAR_WIDTH
        - SERVER_TITLE_WIDTH
        - SERVER_LINE_WIDTH
        - 3 * sizes.gapMedium,
    SERVER_STATS_HEIGHT = SERVER_ROW_HEIGHT - 2 * sizes.gapSmall,
    SERVER_LIST_HEIGHT = SERVER_ROWS_SHOWN * (SERVER_ROW_HEIGHT + sizes.gapTiny) + 2 * RING_ROOM,
    DETAILS_WIDTH = PAGE_WIDTH - 2 * sizes.gapMedium,
})
