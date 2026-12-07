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

-- Every card's sizes follow the game's HUD text (sizes.hudText), which
-- grows with the screen's height (21 pixels at 1080 high), like Base's
-- health card, toasts and kill feed: the main line is that size, a
-- second line a little smaller, a banner's title bigger, and the room
-- round the words three quarters of it.
export type Sizes = { text: number, small: number, big: number, pad: number }

local function sizes(): Sizes
    local text = UI.getTheme().sizes.hudText
    return {
        text = text,
        small = math.max(13, math.round(text * 0.85)), -- never under the game's smallest text
        big = math.round(text * 1.5),
        pad = math.round(text * 0.75),
    }
end

-- The round's card at the top left: a line, and a note under it when
-- there is one. Here so what sits under it knows how tall it is.
local function roundHeight(hasNote: boolean): number
    local size = sizes()
    local height = size.pad * 2 + lineHeight(size.text)
    return if hasNote then height + lineHeight(size.small) else height
end

return table.freeze({
    color = color,
    paint = paint,
    lineHeight = lineHeight,
    linesHeight = linesHeight,
    sizes = sizes,
    roundHeight = roundHeight,
})
