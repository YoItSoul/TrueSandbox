--!strict

-- ============================================================
-- Traitor: your role on screen
-- ============================================================
-- When play starts, a card in the middle of the screen says what you
-- are. Then a card above your health keeps saying it, with your fellow
-- traitors (for traitors) or your marks (for traitors and the
-- inspector), and for traitors the radio key ("Hold X for the radio"). When
-- the round is over, everyone sees who the traitors and the inspector
-- were.
--
-- Your role arrives as a value only you can see ("traitor:role"); the
-- other traitors' names come by message to traitors only.
--
-- The cards follow the player's choices in the game's settings: solid
-- backs with high contrast, colour-blind role colors
-- (client/modules/role_colors.luau), "Player 3" for names in streamer
-- mode (Players.shownNameOf), and no key help with hints off.
-- ============================================================

local Shared = require("../shared/traitor")
local GearWords = require("./modules/gear_words")
local HudCard = require("./modules/hud_card")
local RoleColors = require("./modules/role_colors")

local EDGE = 32 -- pixels from the screen's left edge
-- Above Base's health card (72 pixels tall, 32 from the bottom).
local ABOVE_HEALTH = 116
local BANNER_SECONDS = 4
local PADDING = 16
local EDGE_BAR = 6 -- a bar in the role's color

-- How tall each card is, from the theme's text sizes.
local themeSizes = UI.getTheme().sizes
local ROLE_CARD_HEIGHT = PADDING * 2 + HudCard.linesHeight(themeSizes.bodyText, themeSizes.smallText)
local BANNER_HEIGHT = PADDING * 3 + HudCard.linesHeight(themeSizes.titleText, themeSizes.bodyText) + EDGE_BAR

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
-- traitors, your marks and the gear key for the inspector.
local function roleLine(role: string): string
    if role == "crew" then
        return "Watch who you trust"
    end
    local markCount = GearWords.marks(marks())
    local with = alliesLine()
    if role == "traitor" and with ~= "" then
        return `{with}  ·  {markCount}`
    end
    local gearKey = Input.action("traitor_gear").keyText or "C"
    return if Accessibility.current().hints then `{markCount}  ·  {gearKey} for gear` else markCount
end

-- Traitors' radio key, on the key the player chose for it
-- (client/radio.luau), held or pressed as their toggle talk setting
-- says. Nothing for the others, or with hints off.
local function radioHint(role: string): string
    local choices = Accessibility.current()
    if role ~= "traitor" or not choices.hints then
        return ""
    end
    local radioKey = Input.action("traitor_radio").keyText or "X"
    return if choices.toggleTalk then `{radioKey} for the radio` else `Hold {radioKey} for the radio`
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
        corners = EDGE_BAR / 2,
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
-- The role in its color, and one line under it, in the theme's body
-- and small text sizes. A traitor's radio key sits at the right end
-- of the role's own line. Painted again only when something on it
-- changes (see "Keeping up" below).

local roleCard = UI.canvas({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -ABOVE_HEALTH },
    width = 420,
    height = ROLE_CARD_HEIGHT,
    visible = false,
    draw = function(paint, width, height)
        local role, mine = shownRole, look()
        if not role or not mine then
            return
        end
        local theme = UI.getTheme()
        local sizes = theme.sizes
        local textLeft = EDGE_BAR + PADDING * 1.5
        local lineY = PADDING + HudCard.lineHeight(sizes.bodyText)
        HudCard.paint(paint, width, height)
        paintBar(paint, { x = PADDING / 2 + 4, y = PADDING, width = EDGE_BAR, height = height - PADDING * 2 }, role)
        paint:text({
            text = mine.title,
            x = textLeft,
            y = PADDING,
            textSize = sizes.bodyText,
            bold = true,
            color = RoleColors.forText(role),
        })
        local radio = radioHint(role)
        if radio ~= "" then
            local titleHeight = HudCard.lineHeight(sizes.bodyText)
            paint:text({
                text = radio,
                x = textLeft,
                y = PADDING + (titleHeight - HudCard.lineHeight(sizes.smallText)) / 2,
                width = width - textLeft - PADDING,
                align = "end",
                textSize = sizes.smallText,
                color = theme.colors.muted,
            })
        end
        paint:text({ text = roleLine(role), x = textLeft, y = lineY, textSize = sizes.smallText, color = theme.colors.muted })
    end,
})

-- ============================================================
-- "You are a traitor", in the middle for a few seconds
-- ============================================================

local banner = UI.canvas({
    anchor = "center",
    offset = { x = 0, y = -160 },
    width = 680,
    height = BANNER_HEIGHT,
    visible = false,
    draw = function(paint, width, height)
        local role, mine = shownRole, look()
        if not role or not mine then
            return
        end
        local theme = UI.getTheme()
        local sizes = theme.sizes
        local lineY = PADDING + HudCard.lineHeight(sizes.titleText)
        HudCard.paint(paint, width, height)
        local barY = height - PADDING - EDGE_BAR
        paintCentred(paint, width, {
            text = mine.banner,
            y = PADDING,
            textSize = sizes.titleText,
            bold = true,
            color = RoleColors.forText(role),
        })
        paintCentred(paint, width, { text = mine.line, y = lineY, textSize = sizes.bodyText, color = theme.colors.text })
        paintBar(paint, { x = PADDING, y = barY, width = width - PADDING * 2, height = EDGE_BAR }, role)
    end,
})

-- ============================================================
-- Keeping up
-- ============================================================

local function repaintRole()
    roleCard.visible = shownRole ~= nil
    roleCard:redraw()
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
        banner:redraw()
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
    banner:redraw()
end)

-- The gear and radio keys are named for what the player holds, so
-- picking up the other device paints them again.
Events.InputDeviceChanged:connect(repaintRole)
