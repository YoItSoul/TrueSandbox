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
--   side list | tiles, 5 across (fewer with big text) | tools and settings
--   what Z undoes ........................................ tips
--
-- A scroll keeps room for the focus ring inside each edge
-- (RING_ROOM), and its scroll bar takes gapMedium, so what fills
-- a scroll is LIST_ROOM narrower than the scroll.
--
-- The saved look goes on first, so the sizes fit the player's text
-- size and the game's own (Accessibility textScale, which makes the
-- screen 1920 / textScale wide): the window, its columns, and how many
-- tiles go across fit that screen. `refresh` works it out again when
-- either changes, and whatever `onRefresh` was given resizes to match.
-- ============================================================

local Theme = require("./theme")

local MOST_WINDOW_WIDTH = 1840
local MOST_SIDE_WIDTH = 320
local MOST_TOOLS_WIDTH = 520
local MOST_SEARCH_WIDTH = 620
local SIDE_SHARE = 0.18
local TOOLS_SHARE = 0.29
local SEARCH_SHARE = 0.34
local MOST_BODY_HEIGHT = 820
local OPTIONS_BUTTON_WIDTH = 160
local UNDO_WIDTH = 720
local HOVER_CARD_WIDTH = 400
local NOTE_WIDTH = 720
local SCREEN_WIDTH = 1920
local SCREEN_HEIGHT = 1080
local SCREEN_MARGIN = 12
local MOST_COLUMNS = 5
local LEAST_COLUMNS = 2
local TILE_PER_TEXT = 5.5
local STATUS_PER_TEXT = 1.6
local CAPTION_PER_TEXT = 1.8

local function screenSize(): (number, number)
    local textScale = Accessibility.current().textScale
    return SCREEN_WIDTH / textScale, SCREEN_HEIGHT / textScale
end

local function compute()
    local theme = UI.getTheme()
    local sizes = theme.sizes
    local screenWidth, screenHeight = screenSize()
    local windowWidth = math.floor(math.min(MOST_WINDOW_WIDTH, screenWidth - 2 * SCREEN_MARGIN))
    local sideWidth = math.min(MOST_SIDE_WIDTH, math.floor(windowWidth * SIDE_SHARE))
    local toolsWidth = math.min(MOST_TOOLS_WIDTH, math.floor(windowWidth * TOOLS_SHARE))
    local searchWidth = math.min(MOST_SEARCH_WIDTH, math.floor(windowWidth * SEARCH_SHARE))
    local ringRoom = sizes.focusRing + sizes.focusGap
    local listRoom = sizes.gapMedium + 2 * ringRoom
    local insideWidth = windowWidth - 2 * sizes.gapHuge
    local middleWidth = insideWidth - sideWidth - toolsWidth - 2 * sizes.gapLarge
    local leastTile = sizes.smallText * TILE_PER_TEXT
    local fits = math.floor((middleWidth - listRoom + sizes.gapMedium) / (leastTile + sizes.gapMedium))
    local columns = math.clamp(fits, LEAST_COLUMNS, MOST_COLUMNS)
    local tileWidth = math.floor((middleWidth - listRoom - (columns - 1) * sizes.gapMedium) / columns)
    local statusHeight = math.ceil(sizes.smallText * STATUS_PER_TEXT)
    local captionHeight = math.ceil(sizes.smallText * CAPTION_PER_TEXT)
    local chrome = 2 * sizes.gapHuge + sizes.control + statusHeight + 2 * sizes.gapMedium
    local bodyHeight = math.floor(math.min(MOST_BODY_HEIGHT, screenHeight - 2 * SCREEN_MARGIN - chrome))
    local windowHeight = chrome + bodyHeight
    local middleLeft = (screenWidth - windowWidth) / 2 + sizes.gapHuge + sideWidth + sizes.gapLarge
    local bodyTop = (screenHeight - windowHeight) / 2 + sizes.gapHuge + sizes.control + sizes.gapMedium
    local bodyBottom = bodyTop + bodyHeight
    return {
        WINDOW_WIDTH = windowWidth,
        GAP = sizes.gapMedium,
        SMALL_GAP = sizes.gapSmall,
        TINY_GAP = sizes.gapTiny,
        COLUMN_GAP = sizes.gapLarge,
        BOTTOM_GAP = sizes.gapHuge,
        ROW_HEIGHT = sizes.control,

        SEARCH_WIDTH = searchWidth,
        OPTIONS_BUTTON_WIDTH = OPTIONS_BUTTON_WIDTH,
        TABS_WIDTH = insideWidth - searchWidth - OPTIONS_BUTTON_WIDTH - 2 * sizes.gapMedium,

        SIDE_WIDTH = sideWidth,
        SIDE_ROW_WIDTH = sideWidth - listRoom,
        TOOLS_WIDTH = toolsWidth,
        TOOLS_ROW_WIDTH = toolsWidth - listRoom,
        MIDDLE_WIDTH = middleWidth,
        BODY_HEIGHT = bodyHeight,
        GRID_HEIGHT = bodyHeight - captionHeight - sizes.gapSmall,
        TOOLS_LIST_HEIGHT = bodyHeight - sizes.control - sizes.gapSmall,

        GRID_COLUMNS = columns,
        GRID_GAP = sizes.gapMedium,
        GRID_WIDTH = columns * tileWidth + (columns - 1) * sizes.gapMedium,
        TILE_WIDTH = tileWidth,
        TILE_EDGE = sizes.gapTiny,
        RING_ROOM = ringRoom,
        PICTURE_SIZE = tileWidth - 2 * sizes.gapTiny,

        STATUS_HEIGHT = statusHeight,
        UNDO_WIDTH = math.min(UNDO_WIDTH, math.floor(insideWidth / 2)),
        HINT_WIDTH = insideWidth - math.min(UNDO_WIDTH, math.floor(insideWidth / 2)) - sizes.gapHuge,

        HOVER_CARD_WIDTH = HOVER_CARD_WIDTH,
        MIDDLE_LEFT = middleLeft,
        MIDDLE_RIGHT = middleLeft + middleWidth,
        BODY_TOP = bodyTop,
        BODY_BOTTOM = bodyBottom,

        -- The note that says why something didn't spawn: over the
        -- middle of the tiles, near their bottom, measured from the
        -- middle of the screen so it stays there on taller screens.
        NOTE_WIDTH = NOTE_WIDTH,
        NOTE_OFFSET = {
            x = middleLeft + middleWidth / 2 - screenWidth / 2,
            y = bodyBottom - sizes.gapMedium - sizes.control - screenHeight / 2,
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

Events.SettingsClosed:connect(refresh)

return setmetatable({ refresh = refresh, onRefresh = onRefresh }, { __index = Layout }) :: typeof(Layout) & {
    refresh: () -> (),
    onRefresh: (resize: () -> ()) -> (),
}
