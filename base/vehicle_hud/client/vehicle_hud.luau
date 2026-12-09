--!strict

-- ============================================================
-- Vehicle HUD
-- ============================================================
-- While you sit in a driver's seat, one small card in the bottom right
-- corner shows, from left to right:
--   1. your speed in km/h, with LOW under it while you hold run (the
--      vehicles mod's low gear), or SET while cruise control holds it,
--   2. the vehicle's health and fuel as bars, each only when a mod
--      publishes it (vehicle_damage and vehicle_fuel do),
--   3. the vehicle from above with each of its wheels: whole, half
--      height when flat, or just an outline when it's down to the rim,
--   4. the blinkers and the headlights, lit when they are, for the
--      lights the vehicle has,
--   5. the emergency lights' stage, like E2, while they're on.
-- It reads only what every player's game already knows, so it costs
-- nothing on the network, and it only paints when something on it
-- changes. Everything follows the game's theme and HUD text size.
-- ============================================================

local EDGE = 32 -- pixels from the screen's edges, like Base's cards
local METERS_A_SECOND_IN_KMH = 3.6
local SPEED_UNIT = "km/h"
local LOW_GEAR = "LOW"
local CRUISING = "SET"
local CRUISE_VALUE = "vehicles_cruise"
local HEALTH_VALUE = "vehicle_health"
local FUEL_VALUE = "vehicle_fuel"
local EMERGENCY_VALUE = "emergency_lights_stage"
local HEALTH_LABEL = "Body"
local FUEL_LABEL = "Fuel"
local FRONT_UP = 1 -- Vehicles face +Z, drawn toward the top.

-- Stand-ins for green and red in a colour-blind mode, like the
-- player's own health.
local GOOD_COLOR_BLIND = Color.new(0.0, 0.45, 0.7)
local BAD_COLOR_BLIND = Color.new(0.9, 0.6, 0.0)

-- ============================================================
-- What the card shows
-- ============================================================

type Wheel = { x: number, z: number, tyre: string }

type Shown = {
    speed: number,
    low: boolean,
    cruise: boolean,
    health: number?, -- 0 to 1, or nil without a value
    fuel: number?,
    wheels: { Wheel },
    left: boolean?, -- nil when the vehicle has no such light
    right: boolean?,
    head: boolean?,
    emergency: number?, -- the emergency lights' stage, nil when off
}

local shown: Shown = { speed = 0, low = false, cruise = false, wheels = {} }
local shownKey = ""
local isResized = true

local function share(vehicle: Entity, name: string): number?
    local value = vehicle:getValue(name)
    return if type(value) == "number" then math.round(math.clamp(value, 0, 1) * 100) / 100 else nil
end

local function lamp(vehicle: Entity, name: string): boolean?
    local lights = vehicle.lights
    local light = if lights then lights[name] else nil
    return if light then light.lit else nil
end

local function stageOf(vehicle: Entity): number?
    local value = vehicle:getValue(EMERGENCY_VALUE)
    return if type(value) == "number" and value > 0 then math.floor(value) else nil
end

local function read(vehicle: Entity): Shown
    local wheels = {}
    for _, wheel in vehicle.wheels or {} do
        table.insert(wheels, { x = wheel.position.x, z = wheel.position.z, tyre = wheel.tyre })
    end
    return {
        speed = math.min(999, math.round(vector.magnitude(vehicle.velocity) * METERS_A_SECOND_IN_KMH)),
        low = LocalPlayer.moveInput.run,
        cruise = vehicle:getValue(CRUISE_VALUE) ~= nil,
        health = share(vehicle, HEALTH_VALUE),
        fuel = share(vehicle, FUEL_VALUE),
        wheels = wheels,
        left = lamp(vehicle, "blink_l"),
        right = lamp(vehicle, "blink_r"),
        head = lamp(vehicle, "head"),
        emergency = stageOf(vehicle),
    }
end

-- One string for everything shown, to tell when to paint again.
local function keyOf(now: Shown): string
    local tyres = {}
    for _, wheel in now.wheels do
        table.insert(tyres, wheel.tyre)
    end
    return table.concat({
        tostring(now.speed), tostring(now.low), tostring(now.cruise), tostring(now.health), tostring(now.fuel),
        table.concat(tyres, ","), tostring(now.left), tostring(now.right), tostring(now.head), tostring(now.emergency),
    }, " ")
end

-- ============================================================
-- Sizes and colours
-- ============================================================
-- Every size follows the game's HUD text, which grows with the screen.

type Sizes = {
    text: number, small: number, number: number, card: number, pad: number, gap: number,
    bar: number, barWidth: number, carWidth: number, wheelWidth: number, wheelLength: number, lamp: number,
}

local function sized(): Sizes
    local text = UI.getTheme().sizes.hudText
    return {
        text = text,
        small = math.round(text * 0.75),
        number = math.round(text * 1.75),
        card = math.round(text * 3.2),
        pad = math.round(text * 0.45),
        gap = math.round(text * 0.9),
        bar = math.max(4, math.round(text * 0.4)),
        barWidth = math.round(text * 4),
        carWidth = math.round(text * 1.3),
        wheelWidth = math.max(3, math.round(text * 0.3)),
        wheelLength = math.max(5, math.round(text * 0.55)),
        lamp = math.round(text * 0.6),
    }
end

local function isColorBlind(): boolean
    return Accessibility.current().colorBlind ~= "off"
end

local function good(): Color
    return if isColorBlind() then GOOD_COLOR_BLIND else UI.getTheme().colors.green
end

local function bad(): Color
    return if isColorBlind() then BAD_COLOR_BLIND else UI.getTheme().colors.red
end

-- ============================================================
-- Painting, one part at a time from the left
-- ============================================================
-- Each part paints at `left` and gives back where the next one starts.

local function paintSpeed(paint: Painter, left: number, size: Sizes): number
    local colors = UI.getTheme().colors
    local speed = tostring(shown.speed)
    local digits = UI.measure("000", { textSize = size.number, bold = true })
    local _, numberHeight = UI.measure(speed, { textSize = size.number, bold = true })
    paint:text({ text = speed, x = left, y = (size.card - numberHeight) / 2, width = digits, align = "end", textSize = size.number, bold = true, color = colors.text })
    local unitLeft = left + digits + size.pad
    paint:text({ text = SPEED_UNIT, x = unitLeft, y = size.pad, textSize = size.text, color = colors.muted })
    local mark = if shown.low then LOW_GEAR elseif shown.cruise then CRUISING else nil
    if mark then
        local _, markHeight = UI.measure(mark, { textSize = size.small, bold = true })
        paint:text({ text = mark, x = unitLeft, y = size.card - size.pad - markHeight, textSize = size.small, bold = true, color = colors.accent })
    end
    return unitLeft + UI.measure(SPEED_UNIT, { textSize = size.text }) + size.gap
end

local function paintBar(paint: Painter, left: number, middle: number, label: string, value: number, size: Sizes): ()
    local colors = UI.getTheme().colors
    local labelWidth = math.max(UI.measure(HEALTH_LABEL, { textSize = size.small }), UI.measure(FUEL_LABEL, { textSize = size.small }))
    local _, labelHeight = UI.measure(label, { textSize = size.small })
    paint:text({ text = label, x = left, y = middle - labelHeight / 2, textSize = size.small, color = colors.muted })
    local barLeft = left + labelWidth + size.pad
    local top = middle - size.bar / 2
    paint:rect({ x = barLeft, y = top, width = size.barWidth, height = size.bar, color = colors.sunken })
    paint:rect({ x = barLeft, y = top, width = size.barWidth * value, height = size.bar, color = if value > 0.35 then good() else bad() })
end

local function barsWidth(size: Sizes): number
    local labelWidth = math.max(UI.measure(HEALTH_LABEL, { textSize = size.small }), UI.measure(FUEL_LABEL, { textSize = size.small }))
    return labelWidth + size.pad + size.barWidth
end

local function paintBars(paint: Painter, left: number, size: Sizes): number
    local bars: { { label: string, value: number } } = {}
    if shown.health then
        table.insert(bars, { label = HEALTH_LABEL, value = shown.health })
    end
    if shown.fuel then
        table.insert(bars, { label = FUEL_LABEL, value = shown.fuel })
    end
    if #bars == 0 then
        return left
    end
    for index, bar in bars do
        paintBar(paint, left, size.card * index / (#bars + 1), bar.label, bar.value, size)
    end
    return left + barsWidth(size) + size.gap
end

-- The vehicle from above, front up, its left on the left. Each wheel
-- sits where it is on the vehicle.
local function paintTyre(paint: Painter, x: number, y: number, tyre: string, size: Sizes)
    local colors = UI.getTheme().colors
    if tyre == "flat" then
        local height = size.wheelLength / 2
        paint:rect({ x = x, y = y + size.wheelLength - height, width = size.wheelWidth, height = height, color = bad() })
    elseif tyre == "rim" then
        paint:rect({ x = x, y = y, width = size.wheelWidth, height = size.wheelLength, color = bad(), outline = 1 })
    else
        paint:rect({ x = x, y = y, width = size.wheelWidth, height = size.wheelLength, color = colors.text })
    end
end

local function paintWheels(paint: Painter, left: number, size: Sizes): number
    if #shown.wheels == 0 then
        return left
    end
    local colors = UI.getTheme().colors
    local low: number = math.huge
    local high: number = -math.huge
    local back: number = math.huge
    local front: number = -math.huge
    for _, wheel in shown.wheels do
        low = math.min(low, wheel.x)
        high = math.max(high, wheel.x)
        back = math.min(back, wheel.z)
        front = math.max(front, wheel.z)
    end
    local top = size.pad
    local height = size.card - 2 * size.pad
    local bodyLeft = left + size.wheelWidth / 2
    paint:rect({ x = bodyLeft, y = top, width = size.carWidth, height = height, color = colors.sunken, corners = 2 })
    for _, wheel in shown.wheels do
        local across = if high > low then (high - wheel.x) / (high - low) else 0.5
        local along = if front > back then (front - wheel.z) / (front - back) * FRONT_UP else 0.5
        local x = left + across * size.carWidth
        local y = top + along * (height - size.wheelLength)
        paintTyre(paint, x, y, wheel.tyre, size)
    end
    return left + size.carWidth + size.wheelWidth + size.gap
end

-- A blinker's arrow, pointing left (-1) or right (1).
local function paintArrow(paint: Painter, x: number, middle: number, way: number, color: Color, size: Sizes)
    local half = size.lamp / 2
    local tip = if way < 0 then x else x + size.lamp
    local back = if way < 0 then x + size.lamp else x
    paint:shape({ points = { { x = tip, y = middle }, { x = back, y = middle - half }, { x = back, y = middle + half } }, color = color })
end

local function lampColor(isLit: boolean): Color
    local colors = UI.getTheme().colors
    return if isLit then colors.green else colors.sunken
end

local function paintLamps(paint: Painter, left: number, size: Sizes): number
    local middle = size.card / 2
    local x = left
    if shown.left ~= nil then
        paintArrow(paint, x, middle, -1, lampColor(shown.left == true), size)
        x += size.lamp + size.pad
    end
    if shown.head ~= nil then
        paint:circle({ x = x + size.lamp / 2, y = middle, radius = size.lamp / 2, color = lampColor(shown.head == true) })
        x += size.lamp + size.pad
    end
    if shown.right ~= nil then
        paintArrow(paint, x, middle, 1, lampColor(shown.right == true), size)
        x += size.lamp + size.pad
    end
    return if x > left then x - size.pad + size.gap else left
end

-- The emergency lights' stage, like "E2", while they're on.
local function emergencyText(): string
    return `E{shown.emergency or 0}`
end

local function paintEmergency(paint: Painter, left: number, size: Sizes)
    if not shown.emergency then
        return
    end
    local text = emergencyText()
    local _, height = UI.measure(text, { textSize = size.text, bold = true })
    paint:text({ text = text, x = left, y = (size.card - height) / 2, textSize = size.text, bold = true, color = bad() })
end

-- How wide the card is for what it shows now, the same sum the
-- painting above makes.
local function cardWidth(): number
    local size = sized()
    local width = size.gap + UI.measure("000", { textSize = size.number, bold = true }) + size.pad
    width += UI.measure(SPEED_UNIT, { textSize = size.text }) + size.gap
    if shown.health or shown.fuel then
        width += barsWidth(size) + size.gap
    end
    if #shown.wheels > 0 then
        width += size.carWidth + size.wheelWidth + size.gap
    end
    local lamps = (if shown.left ~= nil then 1 else 0) + (if shown.head ~= nil then 1 else 0) + (if shown.right ~= nil then 1 else 0)
    if lamps > 0 then
        width += lamps * (size.lamp + size.pad) - size.pad + size.gap
    end
    if shown.emergency then
        width += UI.measure(emergencyText(), { textSize = size.text, bold = true }) + size.gap
    end
    return width
end

local function paintAll(paint: Painter)
    local size = sized()
    local left = paintSpeed(paint, size.gap, size)
    left = paintBars(paint, left, size)
    left = paintWheels(paint, left, size)
    left = paintLamps(paint, left, size)
    paintEmergency(paint, left, size)
end

local card = UI.canvas({
    anchor = "bottom_right",
    offset = { x = -EDGE, y = -EDGE },
    width = 200,
    height = 64,
    visible = false,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        paint:rect({ width = width, height = height, color = theme.colors.raised, corners = theme.sizes.corner })
        paintAll(paint)
    end,
})

-- ============================================================
-- Keeping it up to date
-- ============================================================

Events.ScreenResized:connect(function()
    isResized = true
end)

Events.SettingsClosed:connect(function()
    isResized = true
end)

-- The vehicle you're driving, or nil as a passenger or on foot.
local function drivenVehicle(): Entity?
    local vehicle = if LocalPlayer:isValid() and LocalPlayer.isAlive then LocalPlayer.seat else nil
    local seat = if vehicle then vehicle.seats[LocalPlayer.seatNumber or 0] else nil
    return if seat and seat.drives then vehicle else nil
end

-- Frames run only while you drive: sitting down, moving seats or
-- standing up (seatChanged), dying and coming back start or stop them.
local frameListener: Connection? = nil

local function everyFrame()
    local vehicle = drivenVehicle()
    card.visible = vehicle ~= nil
    if not vehicle then
        if frameListener then
            frameListener:disconnect()
            frameListener = nil
        end
        return
    end
    local now = read(vehicle)
    local key = keyOf(now)
    if key == shownKey and not isResized then
        return
    end
    shown, shownKey, isResized = now, key, false
    card.width = cardWidth()
    card.height = sized().card
    card:redraw()
end

local function followSeat()
    if drivenVehicle() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    elseif not frameListener then
        card.visible = false
    end
end

-- Your player only exists once you spawn, so we start listening then.
local isListening = false
local function listenToSeat()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.seatChanged:connect(followSeat)
    end
    followSeat()
end
Events.LocalPlayerSpawned:connect(listenToSeat)
Events.LocalPlayerDied:connect(followSeat)
-- Joining, or this mod reloading, while driving.
listenToSeat()

return {}
