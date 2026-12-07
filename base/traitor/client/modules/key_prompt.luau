--!strict

-- ============================================================
-- Traitor: a key prompt under the middle of the screen
-- ============================================================
-- "E to search Bea's body": a key cap and what it does, on a card
-- under the crosshair. Searching a body is Traitor's own, so it says
-- what it does in words, where Base's use prompt only shows corners
-- round the crosshair. On a controller the key is a round
-- button glyph instead of a cap, like the controller's own. The card
-- is painted again only when the key, the words, or the device change.
-- ============================================================

local HudCard = require("./hud_card")

local HEIGHT = 56
local PADDING = 10
local CAP_HEIGHT = 36
local CAP_SIDES = 10
local BELOW_MIDDLE = 90

local shownKey, shownText = "", ""
local isShownOnController = false

-- The key's name is bold small text.
local function measureKey(): (number, number)
    return UI.measure(shownKey, { textSize = UI.getTheme().sizes.smallText, bold = true })
end

local function capWidth(): number
    return math.max(CAP_HEIGHT, measureKey() + CAP_SIDES * 2)
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local colors, sizes = theme.colors, theme.sizes
    local keyWidth = capWidth()
    local _, keyHeight = measureKey()
    local _, textHeight = UI.measure(shownText, { textSize = sizes.bodyText })
    HudCard.paint(paint, width, height)
    local capTop = (height - CAP_HEIGHT) / 2
    local corners = if isShownOnController then CAP_HEIGHT / 2 else 8
    paint:rect({ x = PADDING, y = capTop, width = keyWidth, height = CAP_HEIGHT, color = colors.text, corners = corners })
    paint:text({
        text = shownKey,
        x = PADDING,
        y = (height - keyHeight) / 2,
        width = keyWidth,
        align = "center",
        textSize = sizes.smallText,
        bold = true,
        color = colors.onAccent,
    })
    paint:text({
        text = shownText,
        x = PADDING + keyWidth + sizes.gapSmall,
        y = (height - textHeight) / 2,
        textSize = sizes.bodyText,
        color = colors.text,
    })
end

-- Made the first time it's needed.
local canvas: UICanvas? = nil

local function made(): UICanvas
    local shown = canvas
        or UI.canvas({
            anchor = "center",
            offset = { x = 0, y = BELOW_MIDDLE },
            width = HEIGHT,
            height = HEIGHT,
            visible = false,
            draw = draw,
        })
    canvas = shown
    return shown
end

local function show(key: string, text: string)
    local shown = made()
    shown.visible = true
    local isOnController = Input.lastDevice() == "controller"
    if key == shownKey and text == shownText and isOnController == isShownOnController then
        return
    end
    shownKey, shownText, isShownOnController = key, text, isOnController
    local sizes = UI.getTheme().sizes
    shown.width = PADDING + capWidth() + sizes.gapSmall + UI.measure(text, { textSize = sizes.bodyText }) + sizes.gapLarge
    shown:redraw()
end

local function hide()
    if canvas then
        canvas.visible = false
    end
end

-- Painted once, so painted again when the player may have changed
-- high contrast in the game's settings.
local function repaint()
    if canvas then
        canvas:redraw()
    end
end

return table.freeze({ show = show, hide = hide, repaint = repaint })
