--!strict

-- ============================================================
-- The HUD every game mode starts with
-- ============================================================
--   * Health, bottom left: a bar and a number.
--   * Ammo, bottom right: what's in the magazine and what's left,
--     for weapons that use ammo (the hand and tool gun don't).
--   * A crosshair in the middle, hidden while you aim down your
--     sights, while a menu has the mouse, while something covers
--     the screen (the scoreboard, chat while you type), and while
--     you're dead.
--
-- Each is a UI.canvas that only paints again when what it shows
-- changes. A game mode built on Base that wants its own HUD can
-- hide these with Messages.post("base:hud", { health = false,
-- ammo = false, crosshair = false }) and draw its own.
--
-- Anything that covers the middle of the screen sends
-- Messages.post("base:hud_covered", { by = "scoreboard",
-- covered = true }), and covered = false when it goes away.
--
-- A colour-blind mode in the game's settings turns the health bar
-- blue and orange instead of green and red.
-- ============================================================

-- Colors and sizes come from the game's theme (UI.getTheme), so the
-- cards match every menu. A card is the theme's raised color, solid,
-- so it reads the same over a bright sky or a dark room.
local EDGE = 32 -- pixels from the screen's edges
local CARD_HEIGHT = 72
local NUMBER_LEFT = 20
local BAR_LEFT = 112
local BAR_TOP = 46
local BAR_HEIGHT = 10
local HEALTHY_COLOR_BLIND = Color.new(0.0, 0.45, 0.7)
local HURT_COLOR_BLIND = Color.new(0.9, 0.6, 0.0)

local function cardColor(): Color
    return UI.getTheme().colors.raised
end

-- Green while you're doing fine and red when you're low, or blue and
-- orange in a colour-blind mode. The number says it too.
local function healthFill(share: number): Color
    local isColorBlind = Accessibility.current().colorBlind ~= "off"
    local colors = UI.getTheme().colors
    if share > 0.35 then
        return if isColorBlind then HEALTHY_COLOR_BLIND else colors.green
    end
    return if isColorBlind then HURT_COLOR_BLIND else colors.red
end

-- A big bold number, centred up and down in a card.
local function paintNumber(paint: Painter, text: string, color: Color): number
    local size = UI.getTheme().sizes.titleText
    local width, height = UI.measure(text, { textSize = size, bold = true })
    paint:text({ text = text, x = NUMBER_LEFT, y = (CARD_HEIGHT - height) / 2, textSize = size, bold = true, color = color })
    return width
end

local shown = { health = true, ammo = true, crosshair = true }
-- What's covering the screen right now, by name, so two at once
-- don't uncover each other.
local coveredBy: { [string]: boolean } = {}

-- ============================================================
-- 1. Health
-- ============================================================
-- The number on the left, and "Health" over a bar on the right. A
-- number too wide for its spot (a mode with thousands of health)
-- pushes the label and bar along, and the card grows to fit.

local health = { now = -1, max = -1 }
local HEALTH_BAR_WIDTH = 140

-- Where the label and the bar start, after the number.
local function healthBarLeft(): number
    local sizes = UI.getTheme().sizes
    local numberWidth = UI.measure(tostring(math.ceil(health.now)), { textSize = sizes.titleText, bold = true })
    return math.max(BAR_LEFT, NUMBER_LEFT + numberWidth + sizes.gapLarge)
end

local function paintBar(paint: Painter, left: number, width: number, color: Color)
    local round = if UI.getTheme().sizes.corner > 0 then BAR_HEIGHT / 2 else 0
    paint:rect({ x = left, y = BAR_TOP, width = width, height = BAR_HEIGHT, color = color, corners = round })
end

local healthCanvas = UI.canvas({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -EDGE },
    width = BAR_LEFT + HEALTH_BAR_WIDTH + 28,
    height = CARD_HEIGHT,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        local share = if health.max > 0 then math.clamp(health.now / health.max, 0, 1) else 0
        local left = healthBarLeft()
        local barWidth = width - left - theme.sizes.gapLarge
        paint:rect({ width = width, height = height, color = cardColor(), corners = theme.sizes.corner })
        paintNumber(paint, tostring(math.ceil(health.now)), theme.colors.text)
        paint:text({ text = "Health", x = left, y = 8, textSize = theme.sizes.smallText, color = theme.colors.muted })
        paintBar(paint, left, barWidth, theme.colors.sunken)
        paintBar(paint, left, barWidth * share, healthFill(share))
    end,
})

-- ============================================================
-- 2. Ammo
-- ============================================================
-- What's in the magazine, big, then what's left, smaller. The card
-- is as wide as the numbers need.

local ammo = { inMagazine = -1, reserve = -1 }

local function reserveText(): string
    return `/ {ammo.reserve}`
end

local function ammoWidth(): number
    local sizes = UI.getTheme().sizes
    local magazineWidth = UI.measure(tostring(ammo.inMagazine), { textSize = sizes.titleText, bold = true })
    local reserveWidth = UI.measure(reserveText(), { textSize = sizes.bodyText })
    return NUMBER_LEFT + magazineWidth + sizes.gapSmall + reserveWidth + sizes.gapLarge
end

local ammoCanvas = UI.canvas({
    anchor = "bottom_right",
    offset = { x = -EDGE, y = -EDGE },
    width = 200,
    height = CARD_HEIGHT,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        paint:rect({ width = width, height = height, color = cardColor(), corners = theme.sizes.corner })
        local colors, sizes = theme.colors, theme.sizes
        local magazineColor = if ammo.inMagazine == 0 then colors.red else colors.text
        local magazineWidth = paintNumber(paint, tostring(ammo.inMagazine), magazineColor)
        local reserveX = NUMBER_LEFT + magazineWidth + sizes.gapSmall
        paint:text({ text = reserveText(), x = reserveX, y = 26, textSize = sizes.bodyText, color = colors.muted })
    end,
})

-- ============================================================
-- 3. Crosshair
-- ============================================================

local GAP = 5
local ARM = 8

local crosshair = UI.canvas({
    anchor = "center",
    width = 40,
    height = 40,
    draw = function(paint, width, height)
        local middleX, middleY = width / 2, height / 2
        local white = Color.new(1, 1, 1, 0.9)
        local shadow = Color.new(0, 0, 0, 0.6)
        for _, color in { shadow, white } do
            local nudge = if color == shadow then 1 else 0
            local lines = {
                { { x = middleX - GAP - ARM, y = middleY }, { x = middleX - GAP, y = middleY } },
                { { x = middleX + GAP, y = middleY }, { x = middleX + GAP + ARM, y = middleY } },
                { { x = middleX, y = middleY - GAP - ARM }, { x = middleX, y = middleY - GAP } },
                { { x = middleX, y = middleY + GAP }, { x = middleX, y = middleY + GAP + ARM } },
            }
            for _, line in lines do
                paint:line({
                    from = { x = line[1].x + nudge, y = line[1].y + nudge },
                    to = { x = line[2].x + nudge, y = line[2].y + nudge },
                    color = color,
                    width = 2,
                })
            end
        end
    end,
})

-- ============================================================
-- 4. Keeping them up to date
-- ============================================================

local aim = Input.action("aim")

-- "base:hud" { health, ammo, crosshair }: false hides that part. A
-- part you leave out stays as it was.
Messages.takeSettings("base:hud", shown)

-- The cards only paint when what they show changes, so paint them
-- again when the player may have changed how they look.
Events.SettingsClosed:connect(function()
    healthCanvas:redraw()
    ammoCanvas:redraw()
end)

Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
    end
end)

Events.Update:connect(function()
    local isPlaying = LocalPlayer.isAlive
    healthCanvas.visible = isPlaying and shown.health
    if healthCanvas.visible and (LocalPlayer.health ~= health.now or LocalPlayer.maxHealth ~= health.max) then
        health.now, health.max = LocalPlayer.health, LocalPlayer.maxHealth
        healthCanvas.width = healthBarLeft() + HEALTH_BAR_WIDTH + UI.getTheme().sizes.gapLarge
        healthCanvas:redraw()
    end

    local weapon = if isPlaying then LocalPlayer.activeWeapon else nil
    local usesAmmo = weapon ~= nil and weapon.magazineSize > 0
    ammoCanvas.visible = usesAmmo and shown.ammo
    if weapon and usesAmmo and (weapon.ammo ~= ammo.inMagazine or weapon.reserveAmmo ~= ammo.reserve) then
        ammo.inMagazine, ammo.reserve = weapon.ammo, weapon.reserveAmmo
        ammoCanvas.width = ammoWidth()
        ammoCanvas:redraw()
    end

    crosshair.visible = isPlaying and shown.crosshair and not aim:isDown() and not Input.isMouseFree()
        and LocalPlayer.seat == nil and next(coveredBy) == nil
end)
