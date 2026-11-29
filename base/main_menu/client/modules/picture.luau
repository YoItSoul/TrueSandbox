--!strict

-- ============================================================
-- The main menu: a map's or a mode's picture
-- ============================================================
-- Every map and mode shows a picture, never a blank box: the one
-- its maker gave it (picture in its mod.toml). A map with none
-- shows a card in its own colors (its [sky]) with its first
-- letter. A mode with none shows its name on a field of color, so
-- a mode never looks like a map.
--
-- The game reads pictures in the background, so the card shows
-- first and the picture covers it a moment later. Nothing here
-- waits for a picture, so opening a list of 300 maps never holds
-- up a frame.
-- ============================================================

local Words = require("./words")

local BANDS = 12
local SKY_SHARE = 0.62
local DIM = 0.6
local MODE_NAME_LINES = 2

export type Look = {
    picture: string?,
    sky: MapSky?,
    name: string,
    isMode: boolean?,
    badge: string?,
    note: string?,
    isDimmed: boolean?,
}

local function mix(from: Color, to: Color, amount: number): Color
    return Color.new(
        from.r + (to.r - from.r) * amount,
        from.g + (to.g - from.g) * amount,
        from.b + (to.b - from.b) * amount,
        1
    )
end

local function withAlpha(color: Color, alpha: number): Color
    return Color.new(color.r, color.g, color.b, alpha)
end

-- The map's own colors: its sky's top and horizon over its ground.
-- A map that leaves them out gets the theme's.
local function colorsOf(sky: MapSky?): (Color, Color, Color)
    local colors = UI.getTheme().colors
    local top = if sky and sky.top then sky.top else mix(colors.blue, colors.sunken, 0.6)
    local horizon = if sky and sky.horizon
        then sky.horizon
        else mix(colors.blue, colors.raised, 0.35)
    local ground = if sky and sky.ground then sky.ground else colors.raised
    return top, horizon, ground
end

local function paintCard(paint: Painter, look: Look, width: number, height: number)
    local top, horizon, ground = colorsOf(look.sky)
    local skyHeight = math.floor(height * SKY_SHARE)
    local band = skyHeight / BANDS
    for index = 0, BANDS - 1 do
        paint:rect({
            y = math.floor(index * band),
            width = width,
            height = math.ceil(band) + 1,
            color = mix(top, horizon, index / (BANDS - 1)),
        })
    end
    paint:rect({ y = skyHeight, width = width, height = height - skyHeight, color = ground })
    if look.name == "" then
        return
    end
    local letters = height * 0.42
    paint:text({
        text = string.upper(string.sub(look.name, 1, 1)),
        y = (height - letters * 1.3) / 2,
        width = width,
        align = "center",
        size = math.max(8, math.floor(letters)),
        bold = true,
        color = withAlpha(UI.getTheme().colors.text, 0.85),
    })
end

-- One of the theme's colors for each mode, picked by its name, so
-- a mode keeps its color and two modes side by side rarely match.
local function hueOf(name: string): Color
    local colors = UI.getTheme().colors
    local hues = { colors.blue, colors.teal, colors.green, colors.yellow, colors.red }
    local sum = 0
    for index = 1, #name do
        sum += string.byte(name, index)
    end
    return hues[sum % #hues + 1]
end

-- A mode's card: its whole name on a field of its color.
local function paintModeCard(paint: Painter, name: string, width: number, height: number)
    local colors = UI.getTheme().colors
    local hue = hueOf(name)
    local band = height / BANDS
    for index = 0, BANDS - 1 do
        paint:rect({
            y = math.floor(index * band),
            width = width,
            height = math.ceil(band) + 1,
            color = mix(mix(hue, colors.sunken, 0.45), colors.sunken, index / BANDS * 0.4),
        })
    end
    local size = math.max(8, math.floor(height * 0.17))
    local lineHeight = size * 1.3
    local lines = string.split(Words.wrap(name, width * 0.84, size, MODE_NAME_LINES), "\n")
    local top = (height - #lines * lineHeight) / 2
    for index, line in lines do
        paint:text({
            text = line,
            y = top + (index - 1) * lineHeight,
            width = width,
            align = "center",
            size = size,
            bold = true,
            shadow = true,
            color = colors.text,
        })
    end
end

-- A pill in the top left corner, like "✓ Picked": words on the
-- accent, so it never relies on color alone.
local function paintBadge(paint: Painter, badge: string, width: number)
    local colors = UI.getTheme().colors
    local size = UI.getTheme().sizes.smallText
    local textWidth = UI.measure(badge, { size = size, bold = true })
    local room = math.floor(size * 0.5)
    paint:rect({
        x = room,
        y = room,
        width = math.min(width - 2 * room, textWidth + 2 * room),
        height = math.floor(size * 1.5),
        color = colors.accent,
        corners = math.floor(size * 0.75),
    })
    paint:text({
        text = badge,
        x = 2 * room,
        y = room * 1.4,
        size = size,
        bold = true,
        color = colors.onAccent,
    })
end

-- A short line on a band of shade along the bottom, like "✓ Works".
local function paintNote(paint: Painter, note: string, width: number, height: number)
    local size = math.floor(UI.getTheme().sizes.smallText * 0.85)
    local bandHeight = math.floor(size * 1.6)
    paint:rect({
        y = height - bandHeight,
        width = width,
        height = bandHeight,
        color = withAlpha(UI.getTheme().colors.sunken, 0.8),
    })
    paint:text({
        text = note,
        x = math.floor(size * 0.4),
        y = height - bandHeight + (bandHeight - size * 1.3) / 2,
        width = width - math.floor(size * 0.8),
        size = size,
        color = UI.getTheme().colors.text,
    })
end

local PICTURE_WIDTH = 1280
local PICTURE_HEIGHT = 720

local function regionFor(width: number, height: number): { x: number, y: number, width: number, height: number }?
    local shown = math.floor(PICTURE_HEIGHT * width / height)
    if shown >= PICTURE_WIDTH then
        return nil
    end
    return { x = math.floor((PICTURE_WIDTH - shown) / 2), y = 0, width = shown, height = PICTURE_HEIGHT }
end

local function paintLook(paint: Painter, look: Look, width: number, height: number)
    if look.isMode then
        paintModeCard(paint, look.name, width, height)
    else
        paintCard(paint, look, width, height)
    end
    local picture = look.picture
    if picture then
        paint:image({ file = picture, width = width, height = height, region = regionFor(width, height) })
    end
    if look.isDimmed then
        paint:rect({
            width = width,
            height = height,
            color = withAlpha(UI.getTheme().colors.sunken, DIM),
        })
    end
    local note = look.note
    if note then
        paintNote(paint, note, width, height)
    end
    local badge = look.badge
    if badge then
        paintBadge(paint, badge, width)
    end
end

-- A drawing function for a canvas that shows `look`.
local function drawing(look: Look): (paint: Painter, width: number, height: number) -> ()
    return function(paint, width, height)
        paintLook(paint, look, width, height)
    end
end

return table.freeze({ paint = paintLook, drawing = drawing, mix = mix, withAlpha = withAlpha })
