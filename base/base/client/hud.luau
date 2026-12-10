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
-- While you spectate, health and ammo hide too: they're yours, and
-- nothing can hurt you while you watch someone else. The game sends
-- no event as spectating starts or stops, so a mod that spectates
-- (Base's admin) sends base:hud_covered then, and the HUD looks again.
--
-- A colour-blind mode in the game's settings turns the health bar
-- blue and orange instead of green and red.
-- ============================================================

-- Colors and sizes come from the game's theme (UI.getTheme), so the
-- cards match every menu. A card is the theme's raised color, solid,
-- so it reads the same over a bright sky or a dark room.
--
-- Every size follows the game's HUD text (sizes.hudText), which grows
-- with the screen's height (21 pixels at 1080 high), so the cards,
-- the toasts, the kill feed and the slots read as one family. The
-- big numbers are 1.75 times it, and a card 3.2 times it is tall.
local EDGE = 32 -- pixels from the screen's edges

type Sizes = { text: number, number: number, card: number, pad: number, numberLeft: number, bar: number, barWidth: number }

local function sized(): Sizes
    local text = UI.getTheme().sizes.hudText
    return {
        text = text,
        number = math.round(text * 1.75),
        card = math.round(text * 3.2),
        pad = math.round(text * 0.45),
        numberLeft = math.round(text * 0.9),
        bar = math.max(4, math.round(text * 0.45)),
        barWidth = math.round(text * 6.7),
    }
end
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
    local size = sized()
    local width, height = UI.measure(text, { textSize = size.number, bold = true })
    paint:text({ text = text, x = size.numberLeft, y = (size.card - height) / 2, textSize = size.number, bold = true, color = color })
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

-- Where the label and the bar start, after the number: past a
-- three-figure number, so 100 and 99 line up, or further for more.
local function healthBarLeft(): number
    local size = sized()
    local function after(text: string): number
        return size.numberLeft + UI.measure(text, { textSize = size.number, bold = true }) + size.numberLeft
    end
    return math.max(after("100"), after(tostring(math.ceil(health.now))))
end

local function healthWidth(): number
    local size = sized()
    return healthBarLeft() + size.barWidth + size.numberLeft
end

-- The bar sits at the bottom of the card, the label at the top.
local function paintBar(paint: Painter, left: number, width: number, color: Color)
    local size = sized()
    local round = if UI.getTheme().sizes.corner > 0 then size.bar / 2 else 0
    paint:rect({ x = left, y = size.card - size.pad - size.bar, width = width, height = size.bar, color = color, corners = round })
end

local healthCanvas = UI.canvas({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -EDGE },
    width = 200,
    height = 64,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        local size = sized()
        local share = if health.max > 0 then math.clamp(health.now / health.max, 0, 1) else 0
        local left = healthBarLeft()
        local barWidth = width - left - size.numberLeft
        paint:rect({ width = width, height = height, color = cardColor(), corners = theme.sizes.corner })
        paintNumber(paint, tostring(math.ceil(health.now)), theme.colors.text)
        paint:text({ text = "Health", x = left, y = size.pad, textSize = size.text, color = theme.colors.muted })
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
    local size = sized()
    local magazineWidth = UI.measure(tostring(ammo.inMagazine), { textSize = size.number, bold = true })
    local reserveWidth = UI.measure(reserveText(), { textSize = size.text })
    return size.numberLeft + magazineWidth + size.pad + reserveWidth + size.numberLeft
end

local ammoCanvas = UI.canvas({
    anchor = "bottom_right",
    offset = { x = -EDGE, y = -EDGE },
    width = 200,
    height = 64,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        local size = sized()
        paint:rect({ width = width, height = height, color = cardColor(), corners = theme.sizes.corner })
        local colors = theme.colors
        local magazineColor = if ammo.inMagazine == 0 then colors.red else colors.text
        local magazineWidth = paintNumber(paint, tostring(ammo.inMagazine), magazineColor)
        local reserveX = size.numberLeft + magazineWidth + size.pad
        -- What's left sits low, near the big number's foot.
        local _, numberHeight = UI.measure("0", { textSize = size.number, bold = true })
        local _, reserveHeight = UI.measure(reserveText(), { textSize = size.text })
        local foot = (size.card + numberHeight) / 2
        paint:text({ text = reserveText(), x = reserveX, y = foot - reserveHeight - size.pad / 3, textSize = size.text, color = colors.muted })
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
-- Each part changes when something happens, so each is shown again
-- then: health as it or your most health changes (healthChanged),
-- everything as you spawn or die or something covers the screen, the
-- ammo card as you draw a weapon, and the crosshair as you aim, sit
-- down or stand up, or a menu frees the mouse. Only the ammo in your
-- weapon sends no event, so it's looked at each frame, and only while
-- you're alive holding a weapon that uses ammo.

local aim = Input.action("aim")
local resized = { health = true, ammo = true }

local function isPlaying(): boolean
    return LocalPlayer:isValid() and LocalPlayer.isAlive and not LocalPlayer.isSpectating
end

local function showHealth()
    healthCanvas.visible = isPlaying() and shown.health
    if healthCanvas.visible and (LocalPlayer.health ~= health.now or LocalPlayer.maxHealth ~= health.max or resized.health) then
        health.now, health.max = LocalPlayer.health, LocalPlayer.maxHealth
        resized.health = false
        healthCanvas.width = healthWidth()
        healthCanvas.height = sized().card
        healthCanvas:redraw()
    end
end

local function showAmmo()
    local weapon = if isPlaying() then LocalPlayer.activeWeapon else nil
    local usesAmmo = weapon ~= nil and weapon.magazineSize > 0
    ammoCanvas.visible = usesAmmo and shown.ammo
    if weapon and usesAmmo and (weapon.ammo ~= ammo.inMagazine or weapon.reserveAmmo ~= ammo.reserve or resized.ammo) then
        ammo.inMagazine, ammo.reserve = weapon.ammo, weapon.reserveAmmo
        resized.ammo = false
        ammoCanvas.width = ammoWidth()
        ammoCanvas.height = sized().card
        ammoCanvas:redraw()
    end
end

local function showCrosshair()
    crosshair.visible = isPlaying() and shown.crosshair and not aim:isDown() and not Input.isMouseFree()
        and LocalPlayer.seat == nil and next(coveredBy) == nil
end

local frameListener: Connection? = nil

local function isHoldingAmmo(): boolean
    local weapon = if isPlaying() then LocalPlayer.activeWeapon else nil
    return weapon ~= nil and weapon.magazineSize > 0
end

local function everyFrame()
    showAmmo()
    if not isHoldingAmmo() and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function showAll()
    showHealth()
    showAmmo()
    showCrosshair()
    if isHoldingAmmo() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

-- "base:hud" { health, ammo, crosshair }: false hides that part. A
-- part you leave out stays as it was.
Messages.takeSettings("base:hud", shown, { changed = showAll })

-- The cards only paint when what they show changes, so paint them
-- again when the player may have changed how they look.
Events.SettingsClosed:connect(function()
    healthCanvas:redraw()
    ammoCanvas:redraw()
end)

-- A new screen size means a new HUD text size: size the cards again.
Events.ScreenResized:connect(function()
    resized.health, resized.ammo = true, true
    showAll()
end)

Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
        showAll()
    end
end)

aim.pressed:connect(showCrosshair)
Events.MouseFreeChanged:connect(showCrosshair)
aim.released:connect(showCrosshair)
Events.LocalPlayerSpawned:connect(showAll)
Events.LocalPlayerDied:connect(showAll)
Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        showAll()
    end
end)

-- Your player only exists once you spawn, so we start listening then.
local isListening = false
local function listenToPlayer()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.healthChanged:connect(showHealth)
        LocalPlayer.seatChanged:connect(showCrosshair)
        LocalPlayer.inventoryChanged:connect(showAll)
    end
end
Events.LocalPlayerSpawned:connect(listenToPlayer)
-- Joining, or this mod reloading, mid-game.
listenToPlayer()
showAll()
