--!strict

-- ============================================================
-- Traitor: the round on screen
-- ============================================================
-- A card at the top left: a dot and the name of what the round is
-- doing, how long it has left, and a line under it when there's
-- something to say (like how many more players it needs). The dot's
-- color always comes with the phase's name in words. Base's "You
-- died" countdown is off, since the dead wait for the next round.
--
-- The card is painted again only when something on it changes: the
-- phase, the note, or the clock's second. With high contrast on in
-- the game's settings, the card is solid
-- (client/modules/hud_card.luau).
-- ============================================================

local Shared = require("../shared/traitor")
local HudCard = require("./modules/hud_card")

local EDGE = 32 -- pixels from the screen's edges
local WIDTH = 340
local PADDING = 16
local DOT_RADIUS = 7

-- Each phase's dot, from the theme's status colors.
local function dotColor(phase: string): Color
    local colors = UI.getTheme().colors
    local dots: { [string]: Color } = {
        [Shared.PREPARING] = colors.yellow,
        [Shared.PLAYING] = colors.green,
        [Shared.OVER] = colors.blue,
        [Shared.WARM_UP] = colors.teal,
    }
    return dots[phase] or colors.muted
end

Messages.post("base:respawn", { automatic = false })

-- What Base's "You died" card says in place of its countdown, since
-- the round brings people back, not Base.
local BACK_NOTES: { [string]: string } = {
    [Shared.WARM_UP] = "You'll be back in a few seconds.",
    [Shared.PREPARING] = "You'll watch the others until the next round.",
    [Shared.PLAYING] = "You'll watch the others until the next round.",
    [Shared.OVER] = "You'll be back when the next round starts.",
}

local phase = Shared.WAITING
local endsAt = 0
local note = ""
-- What the card shows now, to know when to paint it again.
local shownLeft = -1

-- The server says when the phase ends on the game's clock, which this
-- game reads too, so the card counts down to the very moment it ends.
local function secondsLeft(): number
    return if endsAt > 0 then math.max(0, math.ceil(endsAt - Timers.now())) else 0
end

local function textLeft(): number
    return PADDING + DOT_RADIUS * 2 + UI.getTheme().sizes.gapSmall
end

-- Wide enough for the note, and never narrower than WIDTH.
local function cardWidth(): number
    local noteWidth = UI.measure(note, { textSize = UI.getTheme().sizes.smallText })
    return math.max(WIDTH, textLeft() + noteWidth + PADDING)
end

local function cardHeight(): number
    local sizes = UI.getTheme().sizes
    local height = PADDING * 2 + HudCard.lineHeight(sizes.bodyText)
    return if note ~= "" then height + HudCard.lineHeight(sizes.smallText) else height
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local colors, sizes = theme.colors, theme.sizes
    local titleHeight = HudCard.lineHeight(sizes.bodyText)
    local left = textLeft()
    HudCard.paint(paint, width, height)
    local dotY = PADDING + titleHeight / 2
    paint:circle({ x = PADDING + DOT_RADIUS, y = dotY, radius = DOT_RADIUS, color = dotColor(phase) })
    local name = Shared.PHASE_NAMES[phase] or phase
    paint:text({ text = name, x = left, y = PADDING, textSize = sizes.bodyText, bold = true, color = colors.text })
    if endsAt > 0 then
        local clockWidth = width - left - PADDING
        paint:text({
            text = Shared.clock(shownLeft),
            x = left,
            y = PADDING,
            width = clockWidth,
            align = "end",
            textSize = sizes.bodyText,
            color = colors.text,
        })
    end
    if note ~= "" then
        paint:text({ text = note, x = left, y = PADDING + titleHeight, textSize = sizes.smallText, color = colors.muted })
    end
end

local card = UI.canvas({
    anchor = "top_left",
    offset = { x = EDGE, y = EDGE },
    width = WIDTH,
    height = cardHeight(),
    draw = draw,
})

local function repaint()
    card.width = cardWidth()
    card.height = cardHeight()
    card:redraw()
end

Net.listen(Shared.Round, function(data)
    phase = data.phase
    Messages.post("base:respawn", { automatic = false, note = BACK_NOTES[phase] or "" })
    endsAt = data.endsAt
    note = data.note
    shownLeft = secondsLeft()
    repaint()
end)

Events.Update:connect(function()
    local left = secondsLeft()
    if left ~= shownLeft then
        shownLeft = left
        card:redraw()
    end
end)

Events.SettingsClosed:connect(repaint)
