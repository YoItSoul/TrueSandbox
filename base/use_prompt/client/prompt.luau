--!strict

-- ============================================================
-- The use prompt
-- ============================================================
-- Look at something you can use, like a door or a vehicle, and a
-- small box below the middle of the screen says which key to press
-- and what it does: "E to open". The key is whatever you've set for
-- use in the settings window, so it's never wrong.
--
-- The game decides what you'd use (Use.target), the same way the
-- server does when you press it; things say what using them does
-- with entity.useText, a phrase starting with a capital, like "Open"
-- or "Get in". The prompt puts "to" before it and lowers its first
-- letter, so it reads as a sentence.
--
-- It follows the player's choice in the game's settings: with hints
-- off there's no prompt at all.
-- ============================================================

-- The look comes from the game's theme (UI.getTheme): the card is its
-- raised color, the key cap is light with dark letters, and the words
-- are body text. The card is solid, so it reads the same over a
-- bright sky or a dark room.
local HEIGHT = 56
local PADDING = 10
local CAP_HEIGHT = 36
local CAP_SIDES = 10 -- room on each side of the key's name in its cap

-- The use action. Its keyText is the key the player chose for it,
-- on the keyboard or the controller, whichever they play with.
local use = Input.action("use")

local shownKey = ""
local shownText = ""
-- On a controller the key is a round button glyph, like the
-- controller's own; on a keyboard it's a key cap.
local isShownOnController = false

-- "Open" becomes "to open". A first word in capitals, like "TV",
-- keeps them.
local function sentenceFor(useText: string): string
    local first, rest = string.sub(useText, 1, 1), string.sub(useText, 2)
    if not string.match(rest, "^%u") then
        first = string.lower(first)
    end
    return `to {first}{rest}`
end

local function capWidth(key: string): number
    local size = UI.getTheme().sizes.smallText
    return math.max(CAP_HEIGHT, UI.measure(key, { textSize = size, bold = true }) + CAP_SIDES * 2)
end

local function promptWidth(key: string, text: string): number
    local sizes = UI.getTheme().sizes
    return PADDING + capWidth(key) + sizes.gapSmall + UI.measure(text, { textSize = sizes.bodyText }) + sizes.gapLarge
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local colors, sizes = theme.colors, theme.sizes
    local keyWidth = capWidth(shownKey)
    local capTop = (height - CAP_HEIGHT) / 2
    local _, keyHeight = UI.measure(shownKey, { textSize = sizes.smallText, bold = true })
    local _, textHeight = UI.measure(shownText, { textSize = sizes.bodyText })
    paint:rect({ width = width, height = height, color = colors.raised, corners = sizes.corner })
    -- A controller's button is round and a key's corners small, in a look with rounded corners;
    -- both are square in the sharp look.
    local isRound = sizes.corner > 0
    local corners = if not isRound then 0 elseif isShownOnController then CAP_HEIGHT / 2 else sizes.smallCorner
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

local prompt = UI.canvas({
    anchor = "center",
    offset = { x = 0, y = 90 },
    width = 200,
    height = HEIGHT,
    visible = false,
    draw = draw,
})

Events.Update:connect(function()
    local choices = Accessibility.current()
    local target = if choices.hints and LocalPlayer.isAlive then Use.targetOf(LocalPlayer) else nil
    if not target then
        prompt.visible = false
        return
    end
    local key = use.keyText or "Use"
    local text = sentenceFor(target.useText or "Use")
    local isOnController = Input.lastDevice() == "controller"
    if key ~= shownKey or text ~= shownText or isOnController ~= isShownOnController then
        shownKey, shownText, isShownOnController = key, text, isOnController
        prompt.width = promptWidth(key, text)
        prompt:redraw()
    end
    prompt.visible = true
end)
