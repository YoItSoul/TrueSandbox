--!strict

-- ============================================================
-- The main menu: where things sit
-- ============================================================
-- Every size in the menu, in UI pixels (UI.screenSize). One window
-- fills the screen with a margin, square, with a top bar over three
-- columns:
--
--   TRUE SANDBOX | LB  Play  Servers  RB .... Mods  Map editor  Settings  Quit
--   the list     | search  sort ........       | the picked game
--   on the left  | the grid or the table        | and PLAY or JOIN
--
-- It fits any screen. The left and right columns take a share of the
-- width, kept between a least and a most, and the middle takes the
-- rest: as many map tiles fit across it as will, so a bigger screen
-- shows more at once. `refresh` works it all out again when the
-- screen or the text size changes, and whatever `onRefresh` was given
-- resizes to match.
-- ============================================================

local Screen = require("./screen")

local SCREEN_MARGIN = 32
local TOP_HEIGHT = 44
local LINE = 1
local LEFT_SHARE, LEAST_LEFT, MOST_LEFT = 0.135, 200, 280
local RIGHT_SHARE, LEAST_RIGHT, MOST_RIGHT = 0.23, 340, 460
-- A map tile: a picture 16:9-ish, with a line for its name under it.
-- The width a tile aims for: as many fit across as come closest.
local IDEAL_TILE, LEAST_TILE = 236, 150
local PICTURE_SHARE = 0.56
local NAME_ROW = 28
local TOOL_ROW = 36 -- the search and sort row over the middle
local SECTION_HEADING = 30
local PLAY_HEIGHT = 56
local NAME_HEIGHT = 40 -- "Playing as" under PLAY
-- The picked game's name, two lines about it, and who made it.
local INFO_HEIGHT = 104
-- No text sits closer than this to a column's edge.
local TEXT_EDGE = 12
local LABEL_SHARE = 0.36 -- of the right column, for a setting's name

local function compute()
    local sizes = UI.getTheme().sizes
    local screenWidth, screenHeight = Screen.size()
    local windowWidth = Screen.fitWidth(math.huge, SCREEN_MARGIN)
    local windowHeight = Screen.fitHeight(math.huge, SCREEN_MARGIN)
    -- The window is a "line" box: a one-pixel edge and no room inside.
    local insideWidth = windowWidth - 2 * LINE
    local bodyHeight = windowHeight - 2 * LINE - TOP_HEIGHT - LINE
    local leftWidth = math.clamp(math.floor(insideWidth * LEFT_SHARE), LEAST_LEFT, MOST_LEFT)
    local rightWidth = math.clamp(math.floor(insideWidth * RIGHT_SHARE), LEAST_RIGHT, MOST_RIGHT)
    local middleWidth = insideWidth - leftWidth - rightWidth - 2 * LINE
    -- The grid scroll keeps room for its bar on the right.
    local gridRoom = middleWidth - sizes.gapMedium
    local columns = math.clamp(math.round(gridRoom / IDEAL_TILE), 1, math.max(1, math.floor(gridRoom / LEAST_TILE)))
    local tileWidth = math.floor(gridRoom / columns)
    local pictureHeight = math.floor(tileWidth * PICTURE_SHARE)
    local rightInside = rightWidth - 2 * TEXT_EDGE
    local labelWidth = math.floor(rightInside * LABEL_SHARE)
    return {
        SCREEN_WIDTH = screenWidth,
        SCREEN_HEIGHT = screenHeight,
        WINDOW_WIDTH = windowWidth,
        WINDOW_HEIGHT = windowHeight,
        INSIDE_WIDTH = insideWidth,
        TOP_HEIGHT = TOP_HEIGHT,
        BODY_HEIGHT = bodyHeight,
        LINE = LINE,
        GAP = sizes.gapMedium,
        SMALL_GAP = sizes.gapSmall,
        TINY_GAP = sizes.gapTiny,
        BIG_GAP = sizes.gapLarge,
        ROW = sizes.row,
        CONTROL = sizes.control,
        TEXT_EDGE = TEXT_EDGE,

        LEFT_WIDTH = leftWidth,
        LEFT_ROW_WIDTH = leftWidth - sizes.gapMedium,
        RIGHT_WIDTH = rightWidth,
        RIGHT_INSIDE = rightInside,
        LABEL_WIDTH = labelWidth,
        CONTROL_WIDTH = rightInside - labelWidth,
        MIDDLE_WIDTH = middleWidth,
        TOOL_ROW = TOOL_ROW,
        LIST_HEIGHT = bodyHeight - TOOL_ROW - LINE,
        SECTION_HEADING = SECTION_HEADING,
        SECTION_WIDTH = columns * tileWidth,
        ROW_WIDTH = gridRoom,

        COLUMNS = columns,
        TILE_WIDTH = tileWidth,
        PICTURE_HEIGHT = pictureHeight,
        NAME_ROW = NAME_ROW,
        TILE_HEIGHT = pictureHeight + NAME_ROW,

        PICTURE_WIDTH = rightWidth,
        BIG_PICTURE_HEIGHT = math.floor(rightWidth * PICTURE_SHARE),
        PLAY_HEIGHT = PLAY_HEIGHT,
        NAME_HEIGHT = NAME_HEIGHT,
        INFO_HEIGHT = INFO_HEIGHT,
        -- What's left of the right column for its choices, which scroll.
        OPTIONS_HEIGHT = bodyHeight - math.floor(rightWidth * PICTURE_SHARE) - INFO_HEIGHT - PLAY_HEIGHT - NAME_HEIGHT - 3 * LINE,
    }
end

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

-- A size made for the usual text size, grown or shrunk with the
-- player's text size, for the few cards that float over the menu.
local function scaled(pixels: number): number
    return math.floor(pixels * UI.getTheme().sizes.bodyText / 15)
end

Screen.onChanged(refresh)

return setmetatable({ refresh = refresh, onRefresh = onRefresh, scaled = scaled }, { __index = Layout }) :: typeof(Layout) & {
    refresh: () -> (),
    onRefresh: (resize: () -> ()) -> (),
    scaled: (pixels: number) -> number,
}
