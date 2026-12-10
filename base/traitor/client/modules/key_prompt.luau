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

local BELOW_MIDDLE = 90

-- Every size follows the game's HUD text (HudCard.sizes), so the card
-- grows with the screen like the rest of the HUD: the words are that
-- size, the key's name a little smaller in a cap 1.7 times as tall.
type Sizes = { height: number, pad: number, cap: number, capSides: number, key: number, words: number, gap: number }

local function sized(): Sizes
    local size = HudCard.sizes()
    return {
        height = math.round(size.text * 2.6),
        pad = math.round(size.text * 0.5),
        cap = math.round(size.text * 1.7),
        capSides = math.round(size.text * 0.5),
        key = size.small,
        words = size.text,
        gap = math.round(size.text * 0.5),
    }
end

local shownKey, shownText = "", ""
local isShownOnController = false

-- The key's name is bold, a little smaller than the words.
local function measureKey(): (number, number)
    return UI.measure(shownKey, { textSize = sized().key, bold = true })
end

local function capWidth(): number
    local size = sized()
    return math.max(size.cap, measureKey() + size.capSides * 2)
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local colors = theme.colors
    local size = sized()
    local keyWidth = capWidth()
    local _, keyHeight = measureKey()
    local _, textHeight = UI.measure(shownText, { textSize = size.words })
    HudCard.paint(paint, width, height)
    local capTop = (height - size.cap) / 2
    -- A controller's button is round and a key's corners small, in a look with rounded corners;
    -- both are square in the sharp look.
    local isRound = theme.sizes.corner > 0
    local corners = if not isRound then 0 elseif isShownOnController then size.cap / 2 else theme.sizes.smallCorner
    paint:rect({ x = size.pad, y = capTop, width = keyWidth, height = size.cap, color = colors.text, corners = corners })
    paint:text({
        text = shownKey,
        x = size.pad,
        y = (height - keyHeight) / 2,
        width = keyWidth,
        align = "center",
        textSize = size.key,
        bold = true,
        color = colors.onAccent,
    })
    paint:text({
        text = shownText,
        x = size.pad + keyWidth + size.gap,
        y = (height - textHeight) / 2,
        textSize = size.words,
        color = colors.text,
    })
end

-- As wide as the key and its words, with room at the ends.
local function fit(shown: UICanvas)
    local size = sized()
    shown.width = size.pad + capWidth() + size.gap + UI.measure(shownText, { textSize = size.words }) + size.pad * 2
    shown.height = size.height
    shown:redraw()
end

-- Made the first time it's needed.
local canvas: UICanvas? = nil

local function made(): UICanvas
    local shown = canvas
        or UI.canvas({
            anchor = "center",
            offset = { x = 0, y = BELOW_MIDDLE },
            width = 56,
            height = 56,
            visible = false,
            draw = draw,
        })
    canvas = shown
    return shown
end

-- Who shows the prompt now ("bodies", "evidence"), so one part of the
-- mode hiding its prompt never hides another's.
local shownBy = ""
-- Who keeps the prompt for now (evidence while a wipe is under way):
-- nobody else's prompt shows until they let it go.
local takenBy = ""

local function show(key: string, text: string, owner: string?)
    if takenBy ~= "" and (owner or "") ~= takenBy then
        return
    end
    shownBy = owner or ""
    local shown = made()
    shown.visible = true
    local isOnController = Input.lastDevice() == "controller"
    if key == shownKey and text == shownText and isOnController == isShownOnController then
        return
    end
    shownKey, shownText, isShownOnController = key, text, isOnController
    fit(shown)
end

local function hide(owner: string?)
    if owner and owner ~= shownBy then
        return
    end
    if canvas then
        canvas.visible = false
    end
end

-- Painted once, so painted again when the player may have changed
-- high contrast in the game's settings.
local function repaint()
    if canvas then
        fit(canvas)
    end
end

-- A new screen size changes the HUD text, so the card fits again.
Events.ScreenResized:connect(repaint)

local function owner(): string
    return if canvas and canvas.visible then shownBy else ""
end

local function take(by: string)
    takenBy = by
end

local function release(by: string)
    if takenBy == by then
        takenBy = ""
    end
end

return table.freeze({ show = show, hide = hide, repaint = repaint, owner = owner, take = take, release = release })
