--!strict

-- ============================================================
-- The scoreboard: painting one player's row
-- ============================================================
-- Each row is painted on a canvas, so everything sits in the middle
-- of its row (60 pixels on a 1920 x 1080 screen) and lines up with the headings: a round picture
-- with the name's first letter, the name, its tags ("You", "Muted",
-- a role), then each column. Words go left, numbers go right. Ping is
-- bars and a number, and a number with a top (like Standing out of
-- 100) gets a small bar beside it.
--
-- Your own row is tinted, with a bar down its left edge, a "You"
-- tag, and your name in bold, so it's never marked by color alone.
--
-- Everything comes ready from rows.luau (texts already cut to fit),
-- so painting does no measuring and no string building.
-- ============================================================

local Layout = require("./layout")

export type Tag = { text: string, color: Color, width: number }
export type Cell = { text: string, textWidth: number, isText: boolean, isQuiet: boolean, fill: number?, ping: number? }
export type Row = {
    name: string,
    nameWidth: number,
    initial: string,
    isYou: boolean,
    isFaded: boolean,
    tags: { Tag },
    cells: { Cell },
}
export type Look = {
    colors: UIThemeColors,
    sizes: UIThemeSizes,
    outline: number,
    bodyHeight: number,
    smallHeight: number,
    tagHeight: number,
    avatar: number,
    scale: number,
}

local OUTLINE_COLOR = Color.new(0, 0, 0)
local YOU_BAR_WIDTH = 4
local YOU_BAR_INSET = 4
local TAG_EDGE = 2
local PING_BAR_WIDTH = 4
local PING_BAR_GAP = 2
local PING_BAR_SHARES = table.freeze({ 0.3, 0.55, 0.8, 1 })
local PING_BARS_TALL = 0.9
-- Under 50 ms all four bars light, under 100 three, under 150 two.
local PING_BAR_STEPS = table.freeze({ 150, 100, 50 })
local PING_GOOD = 80
local PING_FAIR = 130
local METER_WIDTH = 56
local METER_HEIGHT = 6

type Words = {
    text: string,
    x: number,
    y: number,
    textSize: number,
    color: Color,
    width: number?,
    align: UIAlign?,
    bold: boolean?,
}

local function write(paint: Painter, words: Words, look: Look)
    paint:text({
        text = words.text,
        x = words.x,
        y = words.y,
        textSize = words.textSize,
        color = words.color,
        width = words.width,
        align = words.align,
        bold = words.bold,
        outline = look.outline,
        outlineColor = OUTLINE_COLOR,
    })
end

-- Pills and bars are round in a look with rounded corners, and square
-- in the sharp look.
local function rounded(look: Look, radius: number): number
    return if look.sizes.corner > 0 then radius else 0
end

local function paintYouMark(paint: Painter, width: number, height: number, look: Look)
    local colors, sizes = look.colors, look.sizes
    paint:rect({ width = width, height = height, color = colors.accentSoft, corners = sizes.smallCorner })
    local inset = YOU_BAR_INSET * look.scale
    local barWidth = YOU_BAR_WIDTH * look.scale
    local barHeight = height - 2 * inset
    paint:rect({ y = inset, width = barWidth, height = barHeight, color = colors.accent, corners = rounded(look, barWidth / 2) })
end

local function paintAvatar(paint: Painter, row: Row, x: number, middle: number, look: Look): number
    local colors, sizes = look.colors, look.sizes
    local radius = look.avatar / 2
    local fill = if row.isYou then colors.accent else colors.hover
    paint:circle({ x = x + radius, y = middle, radius = radius, color = fill })
    write(paint, {
        text = row.initial,
        x = x,
        y = middle - look.smallHeight / 2,
        textSize = sizes.smallText,
        color = if row.isYou then colors.onAccent else colors.text,
        width = look.avatar,
        align = "center",
    }, look)
    return x + look.avatar + sizes.gapSmall
end

local function paintTag(paint: Painter, tag: Tag, x: number, middle: number, look: Look): number
    local sizes = look.sizes
    local tall = look.tagHeight
    paint:rect({
        x = x,
        y = middle - tall / 2,
        width = tag.width,
        height = tall,
        color = tag.color,
        corners = rounded(look, tall / 2),
        outline = TAG_EDGE * look.scale,
    })
    write(paint, {
        text = tag.text,
        x = x,
        y = middle - look.smallHeight / 2,
        textSize = sizes.smallText,
        color = tag.color,
        width = tag.width,
        align = "center",
    }, look)
    return x + tag.width + sizes.gapTiny
end

local function paintPingBars(paint: Painter, ping: number, right: number, middle: number, look: Look)
    local colors = look.colors
    local lit = 1
    for _, step in PING_BAR_STEPS do
        if ping < step then
            lit += 1
        end
    end
    local color = if ping < PING_GOOD then colors.green elseif ping < PING_FAIR then colors.yellow else colors.red
    local tall = look.sizes.bodyText * PING_BARS_TALL
    local bottom = middle + tall / 2
    local width, gap = PING_BAR_WIDTH * look.scale, PING_BAR_GAP * look.scale
    local x = right - #PING_BAR_SHARES * (width + gap) + gap
    for index, share in PING_BAR_SHARES do
        local height = tall * share
        local fill = if index <= lit then color else colors.lineStrong
        paint:rect({ x = x, y = bottom - height, width = width, height = height, color = fill, corners = rounded(look, 1) })
        x += width + gap
    end
end

local function paintMeter(paint: Painter, fill: number, right: number, middle: number, look: Look)
    local colors = look.colors
    local width, height = METER_WIDTH * look.scale, METER_HEIGHT * look.scale
    local x, y = right - width, middle - height / 2
    local round = rounded(look, height / 2)
    paint:rect({ x = x, y = y, width = width, height = height, color = colors.sunken, corners = round })
    local filled = width * math.clamp(fill, 0, 1)
    paint:rect({ x = x, y = y, width = filled, height = height, color = colors.muted, corners = round })
end

local function paintCell(paint: Painter, cell: Cell, place: Layout.Cell, middle: number, look: Look)
    local sizes, colors = look.sizes, look.colors
    write(paint, {
        text = cell.text,
        x = place.x,
        y = middle - look.bodyHeight / 2,
        textSize = sizes.bodyText,
        color = if cell.isQuiet then colors.muted else colors.text,
        width = place.width,
        align = if cell.isText then "start" else "end",
    }, look)
    local beside = place.x + place.width - cell.textWidth - sizes.gapSmall
    if cell.ping then
        paintPingBars(paint, cell.ping, beside, middle, look)
    elseif cell.fill then
        paintMeter(paint, cell.fill, beside, middle, look)
    end
end

-- Paints a whole row onto a canvas the size of the row.
local function paintRow(paint: Painter, row: Row, geometry: Layout.Geometry, look: Look)
    local width, height = geometry.rowWidth, geometry.rowHeight
    local middle = height / 2
    if row.isYou then
        paintYouMark(paint, width, height, look)
    end
    local x = paintAvatar(paint, row, geometry.edge, middle, look)
    write(paint, {
        text = row.name,
        x = x,
        y = middle - look.bodyHeight / 2,
        textSize = look.sizes.bodyText,
        color = if row.isFaded then look.colors.muted else look.colors.text,
        bold = row.isYou,
    }, look)
    x += row.nameWidth + look.sizes.gapSmall
    for _, tag in row.tags do
        x = paintTag(paint, tag, x, middle, look)
    end
    for index, cell in row.cells do
        local place = geometry.cells[index]
        if place then
            paintCell(paint, cell, place, middle, look)
        end
    end
end

return table.freeze({ paintRow = paintRow })
