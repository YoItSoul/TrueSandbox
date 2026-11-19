--!strict

-- ============================================================
-- Teams: the badge in the corner
-- ============================================================
-- Which team you're on, small in the top-left corner: a dot in the
-- team's color and the team's name in words, on a light card from the
-- game's theme. It's the only thing this addon puts on screen.
--
-- From the game's settings: in a colour-blind mode, Blue and Red
-- become a blue and an orange that every kind of colour blindness
-- tells apart (the name says which either way), and with high
-- contrast the card is solid instead of a touch see-through.
-- ============================================================

local Shared = require("../shared/teams")

local COLOR_BLIND: { [string]: Color } = {
    Blue = Color.new(0.0, 0.45, 0.7),
    Red = Color.new(0.9, 0.6, 0.0),
}

local EDGE = 32 -- pixels from the screen's edges
local HEIGHT = 48
local PADDING = 16
local DOT_RADIUS = 7
local SEE_THROUGH = 0.92

local shownTeam: string? = nil

local function colorOf(team: string?): Color
    local safe = if team and Accessibility.current().colorBlind ~= "off" then COLOR_BLIND[team] else nil
    return safe or Shared.colorOf(team)
end

local function badgeText(): string
    return if shownTeam then `{shownTeam} team` else ""
end

local function draw(paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local raised = theme.colors.raised
    local alpha = if Accessibility.current().highContrast then 1 else SEE_THROUGH
    local text = badgeText()
    local _, textHeight = UI.measure(text, { size = theme.sizes.smallText, bold = true })
    local card = Color.new(raised.r, raised.g, raised.b, alpha)
    paint:rect({ width = width, height = height, color = card, corners = height / 2 })
    paint:circle({ x = PADDING + DOT_RADIUS, y = height / 2, radius = DOT_RADIUS, color = colorOf(shownTeam) })
    paint:text({
        text = text,
        x = PADDING + DOT_RADIUS * 2 + theme.sizes.gapSmall,
        y = (height - textHeight) / 2,
        size = theme.sizes.smallText,
        bold = true,
        color = theme.colors.text,
    })
end

local badge = UI.canvas({
    anchor = "top_left",
    offset = { x = EDGE, y = EDGE },
    width = HEIGHT,
    height = HEIGHT,
    visible = false,
    draw = draw,
})

local function show(team: any)
    shownTeam = if type(team) == "string" then team else nil
    local sizes = UI.getTheme().sizes
    local textWidth = UI.measure(badgeText(), { size = sizes.smallText, bold = true })
    badge.width = PADDING * 2 + DOT_RADIUS * 2 + sizes.gapSmall + textWidth
    badge.visible = shownTeam ~= nil
    badge:redraw()
end

-- The colour-blind and high contrast choices can change while you play.
Events.SettingsClosed:connect(function()
    badge:redraw()
end)

Events.LocalPlayerSpawned:once(function()
    show(LocalPlayer:getValue(Shared.TEAM))
    LocalPlayer.valueChanged:connect(function(key, value)
        if key == Shared.TEAM then
            show(value)
        end
    end)
end)
