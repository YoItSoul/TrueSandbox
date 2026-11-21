--!strict

-- ============================================================
-- Traitor: the cards on the HUD
-- ============================================================
-- The round, your role, and who was who are painted cards that match
-- the game's theme (UI.getTheme): its raised color, its corners, and
-- its text sizes. A card is solid, so it reads the same over a bright
-- sky or a dark room.
-- ============================================================

local function color(): Color
    return UI.getTheme().colors.raised
end

local function paint(painter: Painter, width: number, height: number)
    painter:rect({ width = width, height = height, color = color(), corners = UI.getTheme().sizes.corner })
end

-- How tall a line of the game's text is, for each pixel of text size.
local LINE_HEIGHT = 1.36

local function lineHeight(textSize: number): number
    return math.ceil(textSize * LINE_HEIGHT)
end

-- How tall a few lines are, one line for each text size given.
local function linesHeight(...: number): number
    local total = 0
    for _, textSize in { ... } do
        total += lineHeight(textSize)
    end
    return total
end

return table.freeze({ color = color, paint = paint, lineHeight = lineHeight, linesHeight = linesHeight })
