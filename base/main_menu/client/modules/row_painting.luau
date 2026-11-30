--!strict

-- ============================================================
-- The main menu: painting a server row's numbers
-- ============================================================
-- The right side of each server row is painted on one canvas,
-- like the scoreboard's rows: from the right edge, the ping as
-- bars and a number, the players, the age rating in an outlined
-- pill (if the server's host gave one), and a padlock when the
-- server needs a password. A
-- favorite gets a star at the row's left edge (paintStar).
--
-- The canvas is always the same width, so every part has a fixed
-- place worked out once, and the numbers line up down the list
-- whatever each server says. A rating is a word in a pill, and
-- full servers and slow pings say so in words too, so nothing is
-- told by color alone.
-- ============================================================

local Layout = require("./layout")

local theme = UI.getTheme()
local colors, sizes = theme.colors, theme.sizes
local WAITING = "…"
local NO_ANSWER = "No answer"
local UNKNOWN_PLAYERS = "–"
local STAR_POINTS = 5
local STAR_OUTER = 10
local STAR_INNER = 4.2
local MILLISECONDS = 1000
local LOCK_WIDTH = 20
local LOCK_BODY_HEIGHT = 14
local LOCK_SHACKLE = 6
local LOCK_LINE = 3
local TAG_WIDTH = 64
local TAG_TALL = 1.5
local TAG_EDGE = 2
-- Wide enough for the biggest servers, "1000 / 1000".
local PLAYERS_WIDTH = math.max(100, math.ceil((UI.measure("1000 / 1000", { textSize = sizes.bodyText }))))
local PING_TEXT_WIDTH = 116
local PING_BAR_WIDTH = 5
local PING_BAR_GAP = 3
local PING_BARS_TALL = 0.9
local PING_BAR_SHARES = table.freeze({ 0.3, 0.55, 0.8, 1 })
local PING_BARS_WIDTH = #PING_BAR_SHARES * (PING_BAR_WIDTH + PING_BAR_GAP) - PING_BAR_GAP
-- Under 50 ms all four bars light, under 100 three, under 150 two.
local PING_BAR_STEPS = table.freeze({ 0.15, 0.1, 0.05 })
local PING_GOOD = 0.08
local PING_FAIR = 0.13

-- Where each part sits on the canvas, from its right edge, so the
-- numbers line up down the list whatever each server says.
local MIDDLE = Layout.SERVER_STATS_HEIGHT / 2
local PING_TEXT_X = Layout.SERVER_STATS_WIDTH - PING_TEXT_WIDTH
local PING_BARS_X = PING_TEXT_X - sizes.gapSmall - PING_BARS_WIDTH
local PLAYERS_X = PING_BARS_X - sizes.gapLarge - PLAYERS_WIDTH
local TAG_X = PLAYERS_X - sizes.gapLarge - TAG_WIDTH
local LOCK_X = TAG_X - sizes.gapMedium - LOCK_WIDTH

local function textHeight(size: number): number
    local _, height = UI.measure("Hg", { textSize = size })
    return height
end

local BODY_HEIGHT = textHeight(sizes.bodyText)
local SMALL_HEIGHT = textHeight(sizes.smallText)

-- A padlock: a ring for the shackle, half hidden by a solid body.
local function paintLock(paint: Painter)
    local top = MIDDLE - (LOCK_BODY_HEIGHT + LOCK_SHACKLE) / 2
    paint:circle({
        x = LOCK_X + LOCK_WIDTH / 2,
        y = top + LOCK_SHACKLE,
        radius = LOCK_SHACKLE,
        color = colors.text,
        outline = LOCK_LINE,
    })
    paint:rect({
        x = LOCK_X,
        y = top + LOCK_SHACKLE,
        width = LOCK_WIDTH,
        height = LOCK_BODY_HEIGHT,
        color = colors.text,
        corners = LOCK_LINE,
    })
end

local function paintTag(paint: Painter, rating: AgeRating?)
    if not rating then
        return
    end
    local tall = math.floor(sizes.smallText * TAG_TALL)
    paint:rect({
        x = TAG_X,
        y = MIDDLE - tall / 2,
        width = TAG_WIDTH,
        height = tall,
        color = colors.accent,
        corners = tall / 2,
        outline = TAG_EDGE,
    })
    paint:text({
        text = rating,
        x = TAG_X,
        y = MIDDLE - SMALL_HEIGHT / 2,
        textSize = sizes.smallText,
        color = colors.accent,
        width = TAG_WIDTH,
        align = "center",
    })
end

-- A favorite that hasn't answered yet has no numbers to show.
local function paintPlayers(paint: Painter, server: ListedServer)
    local isFull = server.players >= server.maxPlayers
    local isKnown = server.maxPlayers > 0
    paint:text({
        text = if isKnown then `{server.players} / {server.maxPlayers}` else UNKNOWN_PLAYERS,
        x = PLAYERS_X,
        y = MIDDLE - BODY_HEIGHT / 2,
        textSize = sizes.bodyText,
        color = if isFull then colors.muted else colors.text,
        width = PLAYERS_WIDTH,
        align = "end",
    })
end

local function litBars(ping: number): number
    local lit = 1
    for _, step in PING_BAR_STEPS do
        if ping < step then
            lit += 1
        end
    end
    return lit
end

local function barColor(ping: number?): Color
    if not ping then
        return colors.lineStrong
    end
    return if ping < PING_GOOD
        then colors.green
        elseif ping < PING_FAIR then colors.yellow
        else colors.red
end

local function paintPingBars(paint: Painter, ping: number?)
    local lit = if ping then litBars(ping) else 0
    local tall = sizes.bodyText * PING_BARS_TALL
    local bottom = MIDDLE + tall / 2
    local x = PING_BARS_X
    for index, share in PING_BAR_SHARES do
        local height = tall * share
        paint:rect({
            x = x,
            y = bottom - height,
            width = PING_BAR_WIDTH,
            height = height,
            color = if index <= lit then barColor(ping) else colors.lineStrong,
            corners = 1,
        })
        x += PING_BAR_WIDTH + PING_BAR_GAP
    end
end

-- "23 ms", or "…" while the game is still asking, or "No answer"
-- (smaller, and dim) for a server that didn't answer it.
local function paintPing(paint: Painter, server: ListedServer, isAsking: boolean)
    local ping = server.pingSeconds
    local size = if ping or isAsking then sizes.bodyText else sizes.smallText
    local text = if isAsking then WAITING else NO_ANSWER
    if ping then
        text = `{math.max(1, math.floor(ping * MILLISECONDS + 0.5))} ms`
    end
    paint:text({
        text = text,
        x = PING_TEXT_X,
        y = MIDDLE - (if size == sizes.bodyText then BODY_HEIGHT else SMALL_HEIGHT) / 2,
        textSize = size,
        color = if ping then colors.text else colors.dim,
        width = PING_TEXT_WIDTH,
        align = "end",
    })
    paintPingBars(paint, ping)
end

-- A five-pointed star in the accent color, in the middle of a
-- canvas Layout.SERVER_STAR_WIDTH wide.
local function paintStar(paint: Painter)
    local points: { Point2 } = {}
    local middleX = Layout.SERVER_STAR_WIDTH / 2
    for index = 0, STAR_POINTS * 2 - 1 do
        local reach = if index % 2 == 0 then STAR_OUTER else STAR_INNER
        local angle = math.pi * index / STAR_POINTS - math.pi / 2
        table.insert(points, {
            x = middleX + reach * math.cos(angle),
            y = MIDDLE + reach * math.sin(angle),
        })
    end
    paint:shape({ points = points, color = colors.accent })
end

local function paintStats(paint: Painter, server: ListedServer, isAsking: boolean)
    paintPing(paint, server, isAsking)
    paintPlayers(paint, server)
    paintTag(paint, server.rating)
    if server.hasPassword then
        paintLock(paint)
    end
end

return table.freeze({ paintStats = paintStats, paintStar = paintStar })
