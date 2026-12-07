--!strict

-- ============================================================
-- Traitor gear: painted tags and the marks you have
-- ============================================================
-- The shop paints a few small things itself: the role tag next to
-- the title, the price tag on each card, and the marks you have
-- left, shown big with a dot for each. Colors and sizes come from
-- the game's theme (UI.getTheme), so they match every other menu.
-- With high contrast on in the game's settings, painted words get
-- a dark outline, like the rest of the menu's words.
-- ============================================================

local Gear = require("../../shared/gear")
local GearWords = require("./gear_words")
local RoleColors = require("./role_colors")

local TAG_LINE = 2
local HIGH_CONTRAST_OUTLINE = 2
local MOST_DOTS = 8
-- How tall a line of the game's text is, for each pixel of text size.
local LINE_HEIGHT = 1.36

-- Where a line of painted things ends on the right, and the height
-- its middle sits at.
type Spot = { right: number, middle: number }

-- "buyable" is filled, "owned" a grey outline, "short" (not enough
-- marks) a red outline.
export type PriceLook = "buyable" | "owned" | "short"

export type Price = { item: Gear.Item, right: number, look: PriceLook }

export type Tag = {
    text: string,
    x: number,
    y: number,
    color: Color,
    isFilled: boolean,
}

local function outline(): number
    return if Accessibility.current().highContrast then HIGH_CONTRAST_OUTLINE else 0
end

local function tagHeight(): number
    local sizes = UI.getTheme().sizes
    return sizes.smallText + sizes.gapMedium
end

local function tagWidth(text: string): number
    local sizes = UI.getTheme().sizes
    local textWidth = UI.measure(text, { textSize = sizes.smallText })
    return textWidth + sizes.gapSmall * 2
end

-- A rounded tag: filled, with dark words on it, or just an outline,
-- with words in the same color.
local function tag(paint: Painter, look: Tag)
    local theme = UI.getTheme()
    local height = tagHeight()
    paint:rect({
        x = look.x,
        y = look.y,
        width = tagWidth(look.text),
        height = height,
        color = look.color,
        corners = if theme.sizes.corner > 0 then height / 2 else 0, -- square in the sharp look
        outline = if look.isFilled then nil else TAG_LINE,
    })
    local _, textHeight = UI.measure(look.text, { textSize = theme.sizes.smallText })
    paint:text({
        text = look.text,
        x = look.x + theme.sizes.gapSmall,
        y = look.y + (height - textHeight) / 2,
        textSize = theme.sizes.smallText,
        color = if look.isFilled then theme.colors.onAccent else look.color,
        outline = if look.isFilled then 0 else outline(),
    })
end

-- "Traitor" or "Inspector" in the role's color, beside the title,
-- lined up with the middle of the title's line.
local function roleTag(parent: UIPanel, role: string): UICanvas
    local word = GearWords.roleName(role)
    local lineHeight = UI.getTheme().sizes.titleText * LINE_HEIGHT
    return UI.canvas({
        parent = parent,
        width = tagWidth(word),
        height = lineHeight,
        draw = function(paint, _width, height)
            tag(paint, {
                text = word,
                x = 0,
                y = (height - tagHeight()) / 2,
                color = RoleColors.forText(role),
                isFilled = false,
            })
        end,
    })
end

-- Dots for the marks: one lit for each you have, and unlit ones up to
-- what a round starts with, so you can see what you've spent.
local function drawDots(paint: Painter, spot: Spot, count: number): number
    local theme = UI.getTheme()
    local radius = theme.sizes.gapTiny
    local step = radius * 2 + theme.sizes.gapTiny
    local dots = math.min(math.max(count, Gear.STARTING_MARKS), MOST_DOTS)
    local left = spot.right - dots * step + theme.sizes.gapTiny
    for index = 1, dots do
        local x = left + (index - 1) * step + radius
        local isLit = index <= count
        paint:circle({
            x = x,
            y = spot.middle,
            radius = radius,
            color = theme.colors.accent,
            outline = if isLit then nil else TAG_LINE,
        })
    end
    return left
end

-- Paints words that end at the spot; gives back where they start.
local function drawWords(paint: Painter, spot: Spot, words: { text: string, textSize: number }): number
    local width, height = UI.measure(words.text, { textSize = words.textSize })
    local left = spot.right - width
    paint:text({
        text = words.text,
        x = left,
        y = spot.middle - height / 2,
        textSize = words.textSize,
        color = UI.getTheme().colors.text,
        outline = outline(),
    })
    return left
end

-- "2 marks to spend" and the dots, lined up on the right. `marks`
-- is read each time it's painted.
local function marksLeft(parent: UIPanel, width: number, marks: () -> number): UICanvas
    local sizes = UI.getTheme().sizes
    return UI.canvas({
        parent = parent,
        width = width,
        height = sizes.control,
        draw = function(paint, shownWidth, height)
            local count = marks()
            local middle = height / 2
            local right = drawDots(paint, { right = shownWidth, middle = middle }, count)
            local words = if count == 1 then "mark to spend" else "marks to spend"
            right = drawWords(paint, { right = right - sizes.gapMedium, middle = middle }, {
                text = words,
                textSize = sizes.bodyText,
            })
            drawWords(paint, { right = right - sizes.gapSmall, middle = middle }, {
                text = tostring(count),
                textSize = sizes.titleText,
            })
        end,
    })
end

local function priceColor(look: PriceLook): Color
    local colors = UI.getTheme().colors
    if look == "owned" then
        return colors.muted
    end
    return if look == "buyable" then colors.accent else colors.red
end

-- The price tag at the top right of a card.
local function priceTag(paint: Painter, price: Price)
    local text = GearWords.marks(price.item.cost)
    tag(paint, {
        text = text,
        x = price.right - tagWidth(text),
        y = 0,
        color = priceColor(price.look),
        isFilled = price.look == "buyable",
    })
end

return table.freeze({
    roleTag = roleTag,
    marksLeft = marksLeft,
    priceTag = priceTag,
})
