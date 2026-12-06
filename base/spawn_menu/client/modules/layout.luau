--!strict

-- ============================================================
-- The spawn menu: where things sit
-- ============================================================
-- Every size in the menu, in UI pixels (UI.screenSize). The window
-- fills the screen with a margin, square, in three columns under one
-- top bar:
--
--   search | LB  kind tabs .......................... RB | TOOLS
--   index  | the picture grid, in sections            | tools  settings
--          |                                          | History
--
-- It fits any screen. The window fills the screen with a margin. The
-- index and the tools column take a share of its width, kept between
-- a least and a most, so they stay usable on a small screen and don't
-- sprawl on a big one; the grid takes the rest, and as many 72-pixel
-- tiles fit across it as will, so a bigger screen shows more at once.
-- History takes as many rows as the height leaves room for. Tiles
-- sit with no gap, a one-pixel line between them. Colors and type come
-- from the game's theme (UI.getTheme()), so the menu follows the
-- look the player picks.
--
-- The saved look goes on first, so the sizes fit the player's text
-- size and the screen. `refresh` works it out again when either
-- changes (Events.ScreenResized), and whatever `onRefresh` was given
-- resizes to match.
-- ============================================================

local Screen = require("./screen")
local Theme = require("./theme")

local SCREEN_MARGIN = 28
local TOP_HEIGHT = 44
-- Each side column's share of the window's width, and the least and
-- most it takes.
local INDEX_SHARE, LEAST_INDEX, MOST_INDEX = 0.11, 170, 260
local TOOLS_SHARE, LEAST_TOOLS, MOST_TOOLS = 0.26, 380, 560
local TOOL_LIST_SHARE = 0.34 -- of the tools column
-- History: about a fifth of the height, 3 to 10 rows.
local HISTORY_SHARE, FEWEST_HISTORY, MOST_HISTORY = 0.2, 3, 10
local HISTORY_ROW = 26
local HEADING_ROW = 30
local TILE = 72 -- the picture square
local LINE = 1 -- pixels between tiles
local SECTION_HEADING = 30
local MARKED_EDGE = 10
local NOTE_WIDTH = 720
local PAGE_WIDTH = 640

local function compute()
    local sizes = UI.getTheme().sizes
    local screenWidth, screenHeight = Screen.size()
    local windowWidth = Screen.fitWidth(math.huge, SCREEN_MARGIN)
    local windowHeight = Screen.fitHeight(math.huge, SCREEN_MARGIN)
    local isSharp = UI.getTheme().style == "sharp"
    -- The window is a "line" box: a one-pixel edge and no room inside.
    local edge = LINE
    local insideWidth = windowWidth - 2 * edge
    local bodyHeight = windowHeight - 2 * edge - TOP_HEIGHT - LINE
    local indexWidth = math.clamp(math.floor(insideWidth * INDEX_SHARE), LEAST_INDEX, MOST_INDEX)
    local toolsWidth = math.clamp(math.floor(insideWidth * TOOLS_SHARE), LEAST_TOOLS, MOST_TOOLS)
    local toolListWidth = math.floor(toolsWidth * TOOL_LIST_SHARE)
    local gridWidth = insideWidth - indexWidth - toolsWidth - 2 * LINE
    -- The grid scroll keeps room for its bar on the right.
    local gridRoom = gridWidth - sizes.gapMedium
    -- A tile is a card of the "tile" style: no room inside, and it
    -- draws its own lines on its right and bottom, so tiles sit with
    -- no gap and the step from one to the next is the tile.
    local card = TILE
    local step = TILE
    local columns = math.max(1, math.floor((gridRoom + LINE) / step))
    local historyRows = math.clamp(math.floor(bodyHeight * HISTORY_SHARE / HISTORY_ROW), FEWEST_HISTORY, MOST_HISTORY)
    local historyHeight = HEADING_ROW + historyRows * HISTORY_ROW
    -- What fits across inside a scroll: its bar takes gapMedium, and
    -- it keeps room for the focus ring inside each edge.
    local listRoom = sizes.gapMedium + 2 * (sizes.focusRing + sizes.focusGap)
    local left = (screenWidth - windowWidth) / 2 + edge
    local top = (screenHeight - windowHeight) / 2 + edge
    return {
        WINDOW_WIDTH = windowWidth,
        WINDOW_HEIGHT = windowHeight,
        INSIDE_WIDTH = insideWidth,
        TOP_HEIGHT = TOP_HEIGHT,
        BODY_HEIGHT = bodyHeight,
        LINE = LINE,
        GAP = sizes.gapMedium,
        SMALL_GAP = sizes.gapSmall,
        TINY_GAP = sizes.gapTiny,
        ROW_HEIGHT = sizes.control,

        -- The Server and Options pages, in the body's place.
        PAGE_ROW_WIDTH = math.min(PAGE_WIDTH, insideWidth),

        INDEX_WIDTH = indexWidth,
        INDEX_ROW_WIDTH = indexWidth - listRoom,
        -- A row card ("marked") keeps this much room inside each end.
        CARD_EDGE = if isSharp then MARKED_EDGE else sizes.gapLarge,
        ROW = sizes.row,
        -- The least room between any text and a column's edge.
        TEXT_EDGE = if isSharp then MARKED_EDGE else sizes.gapLarge,
        SEARCH_WIDTH = indexWidth,

        GRID_WIDTH = gridWidth,
        GRID_COLUMNS = columns,
        TILE = TILE,
        TILE_CARD = card,
        TILE_STEP = step,
        SECTION_HEADING = SECTION_HEADING,
        SECTION_WIDTH = columns * step,

        TOOLS_WIDTH = toolsWidth,
        TOOL_LIST_WIDTH = toolListWidth,
        TOOL_ROW_WIDTH = toolListWidth - listRoom,
        SETTINGS_WIDTH = toolsWidth - toolListWidth - LINE,
        SETTINGS_INSIDE = toolsWidth - toolListWidth - LINE - listRoom - 2 * (if isSharp then MARKED_EDGE else sizes.gapLarge),
        TOOLS_HEIGHT = bodyHeight - historyHeight - LINE,
        HISTORY_HEIGHT = historyHeight,
        HISTORY_ROWS = historyRows,
        HISTORY_MOST = MOST_HISTORY,
        HISTORY_ROW = HISTORY_ROW,
        HEADING_ROW = HEADING_ROW,

        -- Where the grid starts on screen, for the name label under a
        -- tile (grid.luau).
        GRID_LEFT = left + indexWidth + LINE,
        GRID_TOP = top + TOP_HEIGHT + LINE,

        -- The note that says why something didn't spawn: over the
        -- middle of the grid, near its bottom.
        NOTE_WIDTH = math.min(NOTE_WIDTH, gridWidth - 2 * sizes.gapLarge),
        NOTE_OFFSET = {
            x = left + indexWidth + gridWidth / 2 - screenWidth / 2,
            y = top + windowHeight - sizes.gapLarge - sizes.control - screenHeight / 2,
        },
    }
end

Theme.apply()

local Layout = compute()
local refreshed: { () -> () } = {}

local function refresh()
    for key, value in compute() :: any do
        (Layout :: any)[key] = value
    end
    for _, resize in refreshed do
        resize()
    end
end

local function onRefresh(resize: () -> ())
    table.insert(refreshed, resize)
end

Screen.onChanged(refresh)

return setmetatable({ refresh = refresh, onRefresh = onRefresh }, { __index = Layout }) :: typeof(Layout) & {
    refresh: () -> (),
    onRefresh: (resize: () -> ()) -> (),
}
