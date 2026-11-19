--!strict

-- ============================================================
-- The main menu: where things sit
-- ============================================================
-- Every size in the menu, in pixels on a 1920 x 1080 screen. The
-- spaces between things come from the game's theme
-- (UI.getTheme().sizes), so the menu keeps the same rhythm as the
-- game's own Settings window, which it sits next to:
--
--   side column          | the page
--   True Sandbox         | Game mode        | Map
--   Play                 | (a card for each | (a row for each)
--   Find a server        |  game mode)      | Hosting
--   Join a game          |                  | Play
--   Settings ...         |                  |
--   Your name            |                  |
-- ============================================================

local sizes = UI.getTheme().sizes

-- A scroll keeps room for the focus ring inside each edge, and its
-- scroll bar takes gapMedium, so a list inside one is LIST_ROOM
-- narrower than the scroll.
local WINDOW_WIDTH = 1680
local INSIDE_WIDTH = WINDOW_WIDTH - 2 * sizes.gapHuge
local BODY_HEIGHT = 840
local RING_ROOM = sizes.focusRing + sizes.focusGap
local SCROLL_BAR_ROOM = sizes.gapMedium
local LIST_ROOM = SCROLL_BAR_ROOM + 2 * RING_ROOM

local SIDE_WIDTH = 400
local SIDE_INSIDE = SIDE_WIDTH - 2 * sizes.gapHuge
local PAGE_WIDTH = INSIDE_WIDTH - SIDE_WIDTH - sizes.gapHuge
local MODES_WIDTH = 620
local RIGHT_WIDTH = PAGE_WIDTH - MODES_WIDTH - sizes.gapLarge

local CAPTION_HEIGHT = 32
local MAP_COLUMNS = 2
local MAP_ROWS_SHOWN = 3

-- Find a server: a row of search, filters and buttons, a row of
-- sorting and switches, the Every server and Favorites tabs with
-- the status beside them, the list, and the picked server's
-- details. Each server row is one line: a star for a favorite, the
-- name, what it plays and its tags, then the numbers.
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
    WINDOW_WIDTH = WINDOW_WIDTH,
    BODY_HEIGHT = BODY_HEIGHT,
    GAP = sizes.gapMedium,
    SMALL_GAP = sizes.gapSmall,
    TINY_GAP = sizes.gapTiny,
    COLUMN_GAP = sizes.gapLarge,
    BIG_GAP = sizes.gapHuge,
    ROW_HEIGHT = sizes.control,

    SIDE_WIDTH = SIDE_WIDTH,
    SIDE_INSIDE = SIDE_INSIDE,
    SIDE_HEIGHT = BODY_HEIGHT,

    PAGE_WIDTH = PAGE_WIDTH,
    MODES_WIDTH = MODES_WIDTH,
    MODE_CARD_WIDTH = MODES_WIDTH - LIST_ROOM,
    MODE_TEXT_WIDTH = MODES_WIDTH - LIST_ROOM - 2 * sizes.gapMedium,
    MODES_HEIGHT = BODY_HEIGHT - CAPTION_HEIGHT - sizes.gapSmall,

    RIGHT_WIDTH = RIGHT_WIDTH,
    MAP_COLUMNS = MAP_COLUMNS,
    MAP_ROW_WIDTH = math.floor(
        (RIGHT_WIDTH - LIST_ROOM - (MAP_COLUMNS - 1) * sizes.gapTiny) / MAP_COLUMNS
    ),
    MAPS_HEIGHT = MAP_ROWS_SHOWN * sizes.control
        + (MAP_ROWS_SHOWN - 1) * sizes.gapTiny
        + 2 * RING_ROOM,
    CARD_INSIDE = RIGHT_WIDTH - 2 * sizes.gapMedium,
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
