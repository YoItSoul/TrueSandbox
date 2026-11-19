--!strict

-- ============================================================
-- Traitor gear: the pictures on the cards
-- ============================================================
-- Each piece of gear gets a simple picture made of shapes, painted
-- on a sunken square. Shapes are placed as shares of the square
-- (0 is the left or top edge, 1 the right or bottom), so a picture
-- grows and shrinks with the square. Colors come from the game's
-- theme. Pictures never carry words or letters.
-- ============================================================

export type Square = { x: number, y: number, size: number }
type Colors = UIThemeColors

local LINE_SHARE = 0.05
local CORNER_SHARE = 0.04
local DARKER = 0.7

local PISTOL_GRIP = { { 0.16, 0.5 }, { 0.3, 0.5 }, { 0.26, 0.78 }, { 0.12, 0.78 } }
local DECOY_LEFT_FLAP = { { 0.14, 0.42 }, { 0.4, 0.42 }, { 0.32, 0.3 }, { 0.06, 0.3 } }
local DECOY_RIGHT_FLAP = { { 0.4, 0.42 }, { 0.66, 0.42 }, { 0.74, 0.3 }, { 0.48, 0.3 } }
local DART_GUN_GRIP = { { 0.2, 0.52 }, { 0.34, 0.52 }, { 0.3, 0.8 }, { 0.16, 0.8 } }
local DART_TIP = { { 0.8, 0.37 }, { 0.94, 0.43 }, { 0.8, 0.49 } }
local DART_UPPER_FIN = { { 0.62, 0.43 }, { 0.6, 0.33 }, { 0.72, 0.43 } }
local DART_LOWER_FIN = { { 0.62, 0.43 }, { 0.6, 0.53 }, { 0.72, 0.43 } }

local function point(square: Square, across: number, down: number): Point2
    return { x = square.x + across * square.size, y = square.y + down * square.size }
end

local function box(paint: Painter, square: Square, area: { number }, color: Color)
    local size = square.size
    paint:rect({
        x = square.x + area[1] * size,
        y = square.y + area[2] * size,
        width = area[3] * size,
        height = area[4] * size,
        color = color,
        corners = size * CORNER_SHARE,
    })
end

local function shape(paint: Painter, square: Square, corners: { { number } }, color: Color)
    local points: { Point2 } = {}
    for _, corner in corners do
        table.insert(points, point(square, corner[1], corner[2]))
    end
    paint:shape({ points = points, color = color })
end

local function line(paint: Painter, square: Square, ends: { number }, color: Color)
    paint:line({
        from = point(square, ends[1], ends[2]),
        to = point(square, ends[3], ends[4]),
        color = color,
        width = square.size * LINE_SHARE,
    })
end

local function darker(color: Color): Color
    return Color.new(color.r * DARKER, color.g * DARKER, color.b * DARKER)
end

-- A pistol from the side, with a long silencer on the end.
local function quietPistol(paint: Painter, square: Square, colors: Colors)
    box(paint, square, { 0.1, 0.36, 0.46, 0.14 }, colors.muted)
    box(paint, square, { 0.56, 0.38, 0.32, 0.1 }, colors.dim)
    shape(paint, square, PISTOL_GRIP, colors.muted)
    box(paint, square, { 0.3, 0.5, 0.1, 0.07 }, colors.dim)
end

-- A block with a band round it, a short wire, and a red light.
local function wallCharge(paint: Painter, square: Square, colors: Colors)
    box(paint, square, { 0.18, 0.32, 0.64, 0.4 }, colors.dim)
    box(paint, square, { 0.18, 0.46, 0.64, 0.08 }, colors.lineStrong)
    line(paint, square, { 0.32, 0.32, 0.38, 0.18 }, colors.yellow)
    local light = point(square, 0.7, 0.4)
    paint:circle({ x = light.x, y = light.y, radius = 0.05 * square.size, color = colors.red })
end

-- A cardboard box with its flaps open, and lines for the bangs it makes.
local function decoy(paint: Painter, square: Square, colors: Colors)
    local cardboard = darker(colors.yellow)
    box(paint, square, { 0.14, 0.42, 0.52, 0.38 }, cardboard)
    shape(paint, square, DECOY_LEFT_FLAP, colors.yellow)
    shape(paint, square, DECOY_RIGHT_FLAP, colors.yellow)
    box(paint, square, { 0.37, 0.42, 0.06, 0.38 }, darker(cardboard))
    line(paint, square, { 0.76, 0.5, 0.88, 0.44 }, colors.text)
    line(paint, square, { 0.77, 0.6, 0.92, 0.6 }, colors.text)
    line(paint, square, { 0.76, 0.7, 0.88, 0.76 }, colors.text)
end

-- A white case with a handle and a cross.
local function medKit(paint: Painter, square: Square, colors: Colors)
    local handle = point(square, 0.38, 0.2)
    paint:rect({
        x = handle.x,
        y = handle.y,
        width = 0.24 * square.size,
        height = 0.14 * square.size,
        color = colors.text,
        corners = CORNER_SHARE * square.size,
        outline = LINE_SHARE * square.size,
    })
    box(paint, square, { 0.18, 0.3, 0.64, 0.46 }, colors.text)
    local cross = darker(colors.green)
    box(paint, square, { 0.45, 0.38, 0.1, 0.3 }, cross)
    box(paint, square, { 0.35, 0.48, 0.3, 0.1 }, cross)
end

-- A short, stubby gun with a gas can under the barrel, and a dart
-- just leaving it, fins at the back.
local function trackerDart(paint: Painter, square: Square, colors: Colors)
    box(paint, square, { 0.14, 0.38, 0.42, 0.14 }, colors.muted)
    box(paint, square, { 0.36, 0.52, 0.2, 0.08 }, colors.blue)
    shape(paint, square, DART_GUN_GRIP, colors.muted)
    line(paint, square, { 0.62, 0.43, 0.82, 0.43 }, colors.blue)
    shape(paint, square, DART_UPPER_FIN, colors.blue)
    shape(paint, square, DART_LOWER_FIN, colors.blue)
    shape(paint, square, DART_TIP, colors.text)
end

local PICTURES: { [string]: (Painter, Square, Colors) -> () } = {
    quiet_pistol = quietPistol,
    wall_charge = wallCharge,
    decoy = decoy,
    med_kit = medKit,
    tracker_dart = trackerDart,
}

-- Paints the sunken square and, when the item has one, its picture.
local function draw(paint: Painter, itemName: string, square: Square)
    local theme = UI.getTheme()
    paint:rect({
        x = square.x,
        y = square.y,
        width = square.size,
        height = square.size,
        color = theme.colors.sunken,
        corners = theme.sizes.smallCorner,
    })
    local picture = PICTURES[itemName]
    if picture then
        picture(paint, square, theme.colors)
    end
end

return table.freeze({ draw = draw })
