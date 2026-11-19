--!strict

-- ============================================================
-- The spawn menu: where things sit
-- ============================================================
-- Every size in the menu, in pixels on a 1920 x 1080 screen. The
-- spaces between things come from the game's theme
-- (UI.getTheme().sizes), so the menu keeps the same rhythm as
-- every other menu. The window fills the screen with a margin:
--
--   search ........... tabs ........................ Options
--   side list | tiles, 5 across          | tools and settings
--   what Z undoes ........................................ tips
--
-- A scroll keeps room for the focus ring inside each edge
-- (RING_ROOM), and its scroll bar takes gapMedium, so what fills
-- a scroll is LIST_ROOM narrower than the scroll.
-- ============================================================

local sizes = UI.getTheme().sizes

local WINDOW_WIDTH = 1840
local RING_ROOM = sizes.focusRing + sizes.focusGap
local SCROLL_BAR_ROOM = sizes.gapMedium
local LIST_ROOM = SCROLL_BAR_ROOM + 2 * RING_ROOM
local INSIDE_WIDTH = WINDOW_WIDTH - 2 * sizes.gapHuge

local SIDE_WIDTH = 320
local TOOLS_WIDTH = 520
local MIDDLE_WIDTH = INSIDE_WIDTH - SIDE_WIDTH - TOOLS_WIDTH - 2 * sizes.gapLarge

local GRID_COLUMNS = 5
local GRID_GAP = sizes.gapMedium
local TILE_WIDTH =
    math.floor((MIDDLE_WIDTH - LIST_ROOM - (GRID_COLUMNS - 1) * GRID_GAP) / GRID_COLUMNS)

local BODY_HEIGHT = 820
local CAPTION_HEIGHT = 40
local SEARCH_WIDTH = 620
local OPTIONS_BUTTON_WIDTH = 160
local STATUS_HEIGHT = 36
local UNDO_WIDTH = 720

local SCREEN_WIDTH = 1920
local SCREEN_HEIGHT = 1080
local WINDOW_HEIGHT = 2 * sizes.gapHuge
    + sizes.control
    + BODY_HEIGHT
    + STATUS_HEIGHT
    + 2 * sizes.gapMedium
local MIDDLE_LEFT = (SCREEN_WIDTH - WINDOW_WIDTH) / 2 + sizes.gapHuge + SIDE_WIDTH + sizes.gapLarge
local BODY_TOP = (SCREEN_HEIGHT - WINDOW_HEIGHT) / 2
    + sizes.gapHuge
    + sizes.control
    + sizes.gapMedium
local BODY_BOTTOM = BODY_TOP + BODY_HEIGHT

return table.freeze({
    WINDOW_WIDTH = WINDOW_WIDTH,
    GAP = sizes.gapMedium,
    SMALL_GAP = sizes.gapSmall,
    TINY_GAP = sizes.gapTiny,
    COLUMN_GAP = sizes.gapLarge,
    BOTTOM_GAP = sizes.gapHuge,
    ROW_HEIGHT = sizes.control,

    SEARCH_WIDTH = SEARCH_WIDTH,
    OPTIONS_BUTTON_WIDTH = OPTIONS_BUTTON_WIDTH,
    TABS_WIDTH = INSIDE_WIDTH - SEARCH_WIDTH - OPTIONS_BUTTON_WIDTH - 2 * sizes.gapMedium,

    SIDE_WIDTH = SIDE_WIDTH,
    SIDE_ROW_WIDTH = SIDE_WIDTH - LIST_ROOM,
    TOOLS_WIDTH = TOOLS_WIDTH,
    TOOLS_ROW_WIDTH = TOOLS_WIDTH - LIST_ROOM,
    MIDDLE_WIDTH = MIDDLE_WIDTH,
    BODY_HEIGHT = BODY_HEIGHT,
    GRID_HEIGHT = BODY_HEIGHT - CAPTION_HEIGHT - sizes.gapSmall,
    TOOLS_LIST_HEIGHT = BODY_HEIGHT - sizes.control - sizes.gapSmall,

    GRID_COLUMNS = GRID_COLUMNS,
    GRID_GAP = GRID_GAP,
    GRID_WIDTH = GRID_COLUMNS * TILE_WIDTH + (GRID_COLUMNS - 1) * GRID_GAP,
    TILE_WIDTH = TILE_WIDTH,
    TILE_EDGE = sizes.gapTiny,
    RING_ROOM = RING_ROOM,
    PICTURE_SIZE = TILE_WIDTH - 2 * sizes.gapTiny,

    STATUS_HEIGHT = STATUS_HEIGHT,
    UNDO_WIDTH = UNDO_WIDTH,
    HINT_WIDTH = INSIDE_WIDTH - UNDO_WIDTH - sizes.gapHuge,

    HOVER_CARD_WIDTH = 400,
    MIDDLE_LEFT = MIDDLE_LEFT,
    MIDDLE_RIGHT = MIDDLE_LEFT + MIDDLE_WIDTH,
    BODY_TOP = BODY_TOP,
    BODY_BOTTOM = BODY_BOTTOM,

    -- The note that says why something didn't spawn: over the
    -- middle of the tiles, near their bottom. It's measured from
    -- the bottom middle of the screen, so with the menu shut it
    -- sits low in the middle, out of the way.
    NOTE_WIDTH = 720,
    NOTE_OFFSET = {
        x = MIDDLE_LEFT + MIDDLE_WIDTH / 2 - SCREEN_WIDTH / 2,
        y = BODY_BOTTOM - sizes.gapMedium - SCREEN_HEIGHT,
    },
})
