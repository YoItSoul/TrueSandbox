--!strict

-- ============================================================
-- Traitor: your role on screen
-- ============================================================
-- When play starts, a card in the middle of the screen says what you
-- are. Then a card above your health keeps saying it, with your fellow
-- traitors (for traitors) or your marks (for traitors and the
-- inspector). When
-- the round is over, everyone sees who the traitors and the inspector
-- were.
--
-- Your role arrives as a value only you can see ("traitor:role"); the
-- other traitors' names come by message to traitors only.
--
-- The cards follow the player's choices in the game's settings: solid
-- backs with high contrast, colour-blind role colors
-- (client/modules/role_colors.luau), "Player 3" for names in streamer
-- mode (Players.shownNameOf).
-- ============================================================

local Shared = require("../shared/traitor")
local GearWords = require("./modules/gear_words")
local HudCard = require("./modules/hud_card")
local RoleColors = require("./modules/role_colors")

local EDGE = 32 -- pixels from the screen's left edge
-- Above Base's health card: 32 pixels from the bottom, and 3.2 times
-- the game's HUD text tall, which grows with the screen's height.
local function aboveHealth(): number
    local text = UI.getTheme().sizes.hudText
    return 32 + math.round(text * 3.2) + math.round(text * 0.6)
end
local BANNER_SECONDS = 4

-- Every size follows the game's HUD text (HudCard.sizes), so the
-- cards grow with the screen like Base's health card under them.
local function edgeBar(): number -- a bar in the role's color
    return math.max(4, math.round(HudCard.sizes().text * 0.3))
end

local function roleCardHeight(): number
    local size = HudCard.sizes()
    return size.pad * 2 + HudCard.linesHeight(size.text, size.small)
end

local function bannerHeight(): number
    local size = HudCard.sizes()
    return size.pad * 3 + HudCard.linesHeight(size.big, size.text) + edgeBar()
end

type Look = { title: string, banner: string, line: string }
local LOOKS: { [string]: Look } = {
    crew = { title = "Crew", banner = "You're on the crew", line = "Find the traitors before they find you." },
    traitor = { title = "Traitor", banner = "You're a traitor", line = "Take out everyone who isn't on your side." },
    inspector = { title = "Inspector", banner = "You're the inspector", line = "Everyone knows you. Search the bodies and lead the crew." },
}

type Ally = { matchId: string, name: string }

local shownRole: string? = nil
-- The other traitors, or nil before we're told.
local allies: { Ally }? = nil

local function look(): Look?
    return if shownRole then LOOKS[shownRole] else nil
end

local function alliesLine(): string
    if not allies then
        return ""
    end
    local names = {}
    for _, ally in allies do
        table.insert(names, Players.shownNameOf(ally.matchId, ally.name))
    end
    return if #names > 0 then `With {table.concat(names, ", ")}` else "You're on your own"
end

local function marks(): number
    return if LocalPlayer:isValid() then LocalPlayer:getValue("traitor:marks", 0) else 0
end

-- The line under your role: who's with you and your marks for
-- traitors, your marks for the inspector.
local function roleLine(role: string): string
    if role == "crew" then
        return "Watch who you trust"
    end
    local markCount = GearWords.marks(marks())
    local with = alliesLine()
    if role == "traitor" and with ~= "" then
        return `{with}  ·  {markCount}`
    end
    return markCount
end

-- A bar in the role's color, so the card's color matches the role's
-- name written on it.
local function paintBar(paint: Painter, area: { x: number, y: number, width: number, height: number }, role: string)
    paint:rect({
        x = area.x,
        y = area.y,
        width = area.width,
        height = area.height,
        color = RoleColors.of(role),
        corners = if UI.getTheme().sizes.corner > 0 then area.width / 2 else 0,
    })
end

-- A line of text centred across a card.
local function paintCentred(paint: Painter, width: number, line: PaintTextOptions)
    paint:text({
        text = line.text,
        y = line.y,
        width = width,
        align = "center",
        textSize = line.textSize,
        bold = line.bold,
        color = line.color,
    })
end

-- ============================================================
-- Your role, above the health card
-- ============================================================
-- The role in its color, and one line under it, in the HUD text and a
-- little smaller. Painted again only when something on it changes
-- (see "Keeping up" below).

local function roleTextLeft(): number
    local size = HudCard.sizes()
    return math.round(size.pad / 2) + edgeBar() + size.pad
end

-- Wide enough for its line, and at least 20 times the text.
local function roleCardWidth(): number
    local size = HudCard.sizes()
    local role = shownRole
    local lineWidth = if role then UI.measure(roleLine(role), { textSize = size.small }) else 0
    return math.max(size.text * 20, roleTextLeft() + lineWidth + size.pad)
end

local roleCard = UI.canvas({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -aboveHealth() },
    width = 420,
    height = roleCardHeight(),
    visible = false,
    draw = function(paint, width, height)
        local role, mine = shownRole, look()
        if not role or not mine then
            return
        end
        local size = HudCard.sizes()
        local pad = size.pad
        local textLeft = roleTextLeft()
        local lineY = pad + HudCard.lineHeight(size.text)
        HudCard.paint(paint, width, height)
        paintBar(paint, { x = math.round(pad / 2), y = pad, width = edgeBar(), height = height - pad * 2 }, role)
        paint:text({
            text = mine.title,
            x = textLeft,
            y = pad,
            textSize = size.text,
            bold = true,
            color = RoleColors.forText(role),
        })
        local muted = UI.getTheme().colors.muted
        paint:text({ text = roleLine(role), x = textLeft, y = lineY, textSize = size.small, color = muted })
    end,
})

-- ============================================================
-- "You are a traitor", in the middle for a few seconds
-- ============================================================

-- As wide as its words, and at least 32 times the text; it sits well
-- above the crosshair.
local function bannerWidth(): number
    local size = HudCard.sizes()
    local mine = look()
    local widest = 0
    if mine then
        widest = math.max(UI.measure(mine.banner, { textSize = size.big, bold = true }), UI.measure(mine.line, { textSize = size.text }))
    end
    return math.max(size.text * 32, widest + size.pad * 2)
end

local banner = UI.canvas({
    anchor = "center",
    offset = { x = 0, y = -160 },
    width = 680,
    height = bannerHeight(),
    visible = false,
    draw = function(paint, width, height)
        local role, mine = shownRole, look()
        if not role or not mine then
            return
        end
        local size = HudCard.sizes()
        local pad = size.pad
        local lineY = pad + HudCard.lineHeight(size.big)
        HudCard.paint(paint, width, height)
        local bar = edgeBar()
        paintCentred(paint, width, {
            text = mine.banner,
            y = pad,
            textSize = size.big,
            bold = true,
            color = RoleColors.forText(role),
        })
        paintCentred(paint, width, { text = mine.line, y = lineY, textSize = size.text, color = UI.getTheme().colors.text })
        paintBar(paint, { x = pad, y = height - pad - bar, width = width - pad * 2, height = bar }, role)
    end,
})

-- ============================================================
-- Keeping up
-- ============================================================

local function repaintRole()
    roleCard.visible = shownRole ~= nil
    roleCard.width = roleCardWidth()
    roleCard.height = roleCardHeight()
    roleCard:redraw()
end

local function repaintBanner()
    local text = HudCard.sizes().text
    banner.width = bannerWidth()
    banner.height = bannerHeight()
    banner.offset = { x = 0, y = -math.round(text * 7.6) }
    banner:redraw()
end

Net.listen(Shared.Allies, function(data)
    local others: { Ally } = {}
    for index, matchId in data.matchIds do
        if not LocalPlayer:isValid() or matchId ~= LocalPlayer.matchId then
            table.insert(others, { matchId = matchId, name = data.names[index] or "" })
        end
    end
    allies = others
    repaintRole()
end)

Net.listen(Shared.Round, function(data)
    if data.phase == Shared.PREPARING or data.phase == Shared.WAITING or data.phase == Shared.WARM_UP then
        allies = nil
        repaintRole()
    end
end)

Events.Update:connect(function()
    local role = if LocalPlayer:isValid() then LocalPlayer:getValue("traitor:role") else nil
    local current = if type(role) == "string" then role else nil
    if current ~= shownRole then
        shownRole = current
        if current then
            banner:showFor(BANNER_SECONDS)
        else
            banner.visible = false
        end
        repaintRole()
        repaintBanner()
    end
end)

-- Marks come and go as you earn and spend them.
Events.LocalPlayerSpawned:once(function()
    LocalPlayer.valueChanged:connect(function(key)
        if key == "traitor:marks" then
            repaintRole()
        end
    end)
end)

-- Hints, keys, toggle talk, high contrast, and colour-blind colors can
-- all change in the game's settings.
Events.SettingsClosed:connect(function()
    repaintRole()
    repaintBanner()
end)

-- A new screen size changes the HUD text, and the health card's height
-- with it, so the cards resize and move up or down with it.
Events.ScreenResized:connect(function()
    roleCard.offset = { x = EDGE, y = -aboveHealth() }
    repaintRole()
    repaintBanner()
end)

