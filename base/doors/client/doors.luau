--!strict

local Shared = require("../shared/doors")
require("../shared/spawnlist")

-- ============================================================
-- 1. The use key
-- ============================================================
-- The game's use key (E to start with) tries the handle: the
-- server opens or closes the door you look at, or tells you it's
-- locked. This side only watches the key, to know when you let go,
-- and names it in the hint (its keyText: the key the player chose,
-- on the keyboard or the controller, whichever they play with).

local use = Input.action("use")

-- ============================================================
-- 2. The lock card
-- ============================================================
-- Try a locked handle and a card says "Locked". Keep holding use and
-- it says "Picking the lock" over a bar that fills, then "Unlocked"
-- once the server says the lock is open. The words and the shape of
-- the lock say what's happening, so nobody has to tell colors apart.
--
-- It sits just under the use prompt (base/use_prompt puts its 56
-- pixel box 90 pixels below the middle of the screen), so the two
-- never cover each other, and it's painted the same way: the game's
-- theme (UI.getTheme) on a solid card, with an edge round the bar when
-- high contrast is on. With hints off in the game's
-- settings, the "Hold E" line is left out; the card itself still
-- shows, since it tells you what happened, not what to press.

local SHOWN_SECONDS = 1.5 -- How long "It's locked" and "You picked the lock" stay up.
local PROMPT_BOTTOM = 90 + 56 / 2
local PADDING = 10
local ICON_SIZE = 36
local BAR_HEIGHT = 8
local BAR_WIDTH = 220 -- The shortest the bar gets, in pixels.

type State = "hidden" | "locked" | "picking" | "unlocked"

local TITLES = table.freeze({
    hidden = "",
    locked = "It's locked",
    picking = "Picking the lock",
    unlocked = "You picked the lock",
} :: { [State]: string })

local state: State = "hidden"
local hideAt = 0
local pickEndsAt = 0
local hint = ""
local isHighContrast = false
-- How much of the bar is filled, in pixels, the last time it was painted.
local shownFill = 0


-- ============================================================
-- 3. Painting the lock
-- ============================================================
-- A padlock: a rounded body with a keyhole, and a shackle on top.
-- Shut, both legs of the shackle go into the body; open, it's lifted
-- and its left leg hangs free. The shapes are worked out once here,
-- since the icon always sits in the card's top left corner.

-- Sizes in pixels, inside the icon's 36 pixel square.
local LOCK_MIDDLE = PADDING + ICON_SIZE / 2
local BODY_TOP = PADDING + 16
local BODY_WIDTH = 22
local BODY_HEIGHT = 17
local SHACKLE_OUTER = 8
local SHACKLE_INNER = 4.5
local SHACKLE_LIFT = 6 -- How far an open shackle rises.
local KEYHOLE_RADIUS = 2.5
local ARC_STEPS = 8

-- The shackle as one outline: up the left leg's outside, over the top,
-- down the right leg, then back along the inside. A leg that reaches
-- below the body's top goes into the body. Angles count counterclockwise
-- from the right, as the screen shows them (y grows downward).
local function shackle(top: number, leftBottom: number): { Point2 }
    local middle = vector.create(LOCK_MIDDLE, top + SHACKLE_OUTER, 0)
    local rightBottom = BODY_TOP + 2
    local points: { Point2 } = {}
    local function add(x: number, y: number)
        table.insert(points, vector.create(x, y, 0))
    end
    local function around(radius: number, fromDegrees: number, toDegrees: number)
        for step = 0, ARC_STEPS do
            local angle = math.rad(math.lerp(fromDegrees, toDegrees, step / ARC_STEPS))
            add(middle.x + math.cos(angle) * radius, middle.y - math.sin(angle) * radius)
        end
    end
    add(LOCK_MIDDLE - SHACKLE_OUTER, leftBottom)
    around(SHACKLE_OUTER, 180, 0)
    add(LOCK_MIDDLE + SHACKLE_OUTER, rightBottom)
    add(LOCK_MIDDLE + SHACKLE_INNER, rightBottom)
    around(SHACKLE_INNER, 0, 180)
    add(LOCK_MIDDLE - SHACKLE_INNER, leftBottom)
    return points
end

local SHUT_SHACKLE = shackle(PADDING + 5, BODY_TOP + 2)
local OPEN_SHACKLE = shackle(PADDING + 5 - SHACKLE_LIFT, BODY_TOP - SHACKLE_LIFT)

local function paintLock(paint: Painter, color: Color, hole: Color)
    local outline = if state == "unlocked" then OPEN_SHACKLE else SHUT_SHACKLE
    paint:shape({ points = outline, color = color })
    paint:rect({
        x = LOCK_MIDDLE - BODY_WIDTH / 2,
        y = BODY_TOP,
        width = BODY_WIDTH,
        height = BODY_HEIGHT,
        color = color,
        corners = 4,
    })
    paint:circle({ x = LOCK_MIDDLE, y = BODY_TOP + 6, radius = KEYHOLE_RADIUS, color = hole })
    paint:rect({ x = LOCK_MIDDLE - 1, y = BODY_TOP + 7, width = 2, height = 5, color = hole })
end

-- ============================================================
-- 4. Painting the card
-- ============================================================

local function textLeft(): number
    return PADDING + ICON_SIZE + UI.getTheme().sizes.gapSmall
end

-- The line under the title: the hint, or the bar while picking.
local function hasSecondLine(): boolean
    return state ~= "locked" or hint ~= ""
end

local function smallLineHeight(): number
    local _, height = UI.measure(TITLES.locked, { textSize = UI.getTheme().sizes.smallText })
    return height
end

-- The bar: a sunken track, filled with the highlight while picking and
-- all the way, in green, once it's open. High contrast rings the track
-- so its end shows against the card.
local function paintBar(paint: Painter, top: number, width: number)
    local colors = UI.getTheme().colors
    local function stripe(length: number, color: Color, outline: number?)
        paint:rect({
            x = textLeft(),
            y = top + (smallLineHeight() - BAR_HEIGHT) / 2,
            width = length,
            height = BAR_HEIGHT,
            color = color,
            corners = BAR_HEIGHT / 2,
            outline = outline,
        })
    end
    stripe(width, colors.sunken)
    local filled = if state == "unlocked" then width else shownFill
    if filled > 0 then
        stripe(filled, if state == "unlocked" then colors.green else colors.accent)
    end
    if isHighContrast then
        stripe(width, colors.muted, 1)
    end
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local colors, sizes = theme.colors, theme.sizes
    local raised = colors.raised
    paint:rect({
        width = width,
        height = height,
        color = raised,
        corners = sizes.corner,
    })
    paintLock(paint, if state == "unlocked" then colors.green else colors.text, raised)
    local title = TITLES[state]
    local _, titleHeight = UI.measure(title, { textSize = sizes.bodyText })
    paint:text({
        text = title,
        x = textLeft(),
        y = PADDING + (ICON_SIZE - titleHeight) / 2,
        textSize = sizes.bodyText,
        color = colors.text,
    })
    local secondTop = PADDING + ICON_SIZE
    if state == "locked" and hint ~= "" then
        paint:text({
            text = hint,
            x = textLeft(),
            y = secondTop,
            textSize = sizes.smallText,
            color = colors.muted,
        })
    elseif state ~= "locked" then
        paintBar(paint, secondTop, width - textLeft() - sizes.gapLarge)
    end
end

-- One width for every state, so the card doesn't jump as it changes.
local function cardWidth(): number
    local sizes = UI.getTheme().sizes
    local widest = math.max(BAR_WIDTH, UI.measure(hint, { textSize = sizes.smallText }))
    for _, title in TITLES do
        widest = math.max(widest, UI.measure(title, { textSize = sizes.bodyText }))
    end
    return textLeft() + widest + sizes.gapLarge
end

local card = UI.canvas({
    anchor = "center",
    offset = { x = 0, y = PROMPT_BOTTOM },
    width = BAR_WIDTH,
    height = ICON_SIZE,
    visible = false,
    draw = draw,
})

-- The card's top stays put just under the prompt; it grows downward.
local function layOut()
    local choices = Accessibility.current()
    isHighContrast = choices.highContrast
    hint = if choices.hints then `Hold {use.keyText or "Use"} to pick the lock` else ""
    local height = PADDING * 2 + ICON_SIZE + if hasSecondLine() then smallLineHeight() else 0
    card.width = cardWidth()
    card.height = height
    card.offset = { x = 0, y = PROMPT_BOTTOM + UI.getTheme().sizes.gapTiny + height / 2 }
    card:redraw()
end

local function barFill(progress: number): number
    local barWidth = card.width - textLeft() - UI.getTheme().sizes.gapLarge
    return math.floor(barWidth * math.clamp(progress, 0, 1))
end

local function show(next: State, now: number)
    state = next
    hideAt = now + SHOWN_SECONDS
    shownFill = 0
    card.visible = next ~= "hidden"
    if card.visible then
        layOut()
    end
end

-- ============================================================
-- 5. What the server says
-- ============================================================
-- The server picks the lock, so it says when it's open; it also says
-- when picking stopped because you looked away. When you start, it
-- says when the lock opens if you keep holding (endsAt), on the game's
-- clock, which this game reads too (Timers.now()). So the bar fills
-- to the very moment the server opens it, at any frame rate.

Net.listen(Shared.Locked, function(data)
    pickEndsAt = data.endsAt
    show(if use:isDown() then "picking" else "locked", Timers.now())
end)

Net.listen(Shared.PickEnded, function(data)
    if data.picked then
        show("unlocked", Timers.now())
    elseif state == "picking" then
        show("locked", Timers.now())
    end
end)

Events.LocalPlayerDied:connect(function()
    show("hidden", Timers.now())
end)

-- Painted again only when something changed: while picking, when the
-- bar has grown by a whole pixel.
local function followPicking(now: number)
    if not use:isDown() then
        show("locked", now)
        return
    end
    local filled = barFill(1 - (pickEndsAt - now) / Shared.PICK_SECONDS)
    if filled ~= shownFill then
        shownFill = filled
        card:redraw()
    end
end

Events.Update:connect(function()
    if state == "hidden" then
        return
    end
    local now = Timers.now()
    if state == "picking" then
        followPicking(now)
    elseif now >= hideAt then
        show("hidden", now)
        return
    end
    local choices = Accessibility.current()
    if choices.highContrast ~= isHighContrast or choices.hints ~= (hint ~= "") then
        layOut()
    end
end)
