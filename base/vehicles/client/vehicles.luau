--!strict

-- ============================================================
-- Vehicles: changing seats, the camera, the horn, and the readout
-- ============================================================
-- Use (E) gets you into the vehicle you're looking at, or out of the
-- one you're in; the server handles that (see server/vehicles.luau).
-- Crouch (Ctrl) and a seat's number change seats; the number keys on
-- their own still change weapons, so passengers keep theirs. On a
-- controller, hold crouch (B) and press right or left on the D-pad for
-- the next or previous free seat.
-- While you ride, the camera circles the vehicle with your mouse: a
-- camera rig on the "tool" layer that follows the vehicle and turns
-- with your look (turnWith = "look"), so it sits behind where you
-- look, a little above. The engine moves it every frame, eased, and
-- stops it in front of walls. Your look turns with the vehicle, so
-- with the mouse still it stays behind as you drive. Tapping crouch
-- (Ctrl) on its own switches to your own eyes in the seat and back.
-- Holding the horn key (J, or the right stick on a controller)
-- sounds the horn, and the cruise key (Semicolon, or down on the
-- D-pad) holds your speed. While you drive, a card in the bottom right shows
-- your speed, and the vehicle's health when it has any. When a mod
-- keeps you out of a seat, the server tells you why with a toast.
-- ============================================================

local Shared = require("../shared/vehicles")

-- Where the camera sits: 9 m behind your look, aiming 2 m above the
-- vehicle's middle, catching up in about a third of a second.
local CHASE = table.freeze({
    layer = "tool",
    offset = vector.create(0, 2, 0),
    distance = 9,
    pitch = 0,
    turnWith = "look",
    smoothSeconds = 0.3,
    collide = true,
} :: CameraRigOptions)

-- ============================================================
-- 1. Changing seats
-- ============================================================
-- Holding crouch (Ctrl), a number key asks the server for that seat
-- (seat 1 is usually the driver's). Without crouch, the number keys are
-- the weapon keys as always: while you sit, the game leaves a number
-- pressed with crouch held to us and picks no weapon with it. We only
-- ask for a seat the vehicle has and that isn't yours already. Whether
-- you may move is the server's call alone: the game mode may have
-- turned seat switching off, a mod may keep you out of that seat, or
-- someone may have just sat there.

local crouch = Input.action("crouch")
local pickedSeat = false -- Whether a number went with this press of crouch.

Events.KeyPressed:connect(function(key)
    local seat = tonumber(key)
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not seat or not vehicle or not crouch:isDown() then
        return
    end
    pickedSeat = true
    if vehicle.seats[seat] and LocalPlayer.seatNumber ~= seat then
        Net.send(Shared.ChangeSeat, { seat = seat })
    end
end)

-- A controller has no number keys, so it steps instead: with crouch (B)
-- held, D-pad right asks for the next seat round the vehicle and left
-- for the one before, passing seats someone sits in. Two actions of
-- our own, so players can move them in their key settings. Like the
-- numbers, they only count with crouch held, so a stray press never
-- moves a driver.
local nextSeat = Input.action("vehicles_next_seat", {
    buttons = { "DpadRight" },
    title = "Next seat (hold crouch)",
    category = "Vehicles",
})
local previousSeat = Input.action("vehicles_previous_seat", {
    buttons = { "DpadLeft" },
    title = "Previous seat (hold crouch)",
    category = "Vehicles",
})

-- The first free seat `step` at a time round the vehicle from `from`.
local function freeSeatFrom(vehicle: Entity, from: number, step: number): number?
    local count = #vehicle.seats
    for turn = 1, count - 1 do
        local seat = (from - 1 + step * turn) % count + 1
        if not vehicle.seats[seat].occupant then
            return seat
        end
    end
    return nil
end

local function stepSeat(step: number)
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not vehicle or not crouch:isDown() then
        return
    end
    pickedSeat = true
    local seat = freeSeatFrom(vehicle, LocalPlayer.seatNumber or 1, step)
    if seat then
        Net.send(Shared.ChangeSeat, { seat = seat })
    end
end

nextSeat.pressed:connect(function()
    stepSeat(1)
end)
previousSeat.pressed:connect(function()
    stepSeat(-1)
end)

-- ============================================================
-- 2. The camera
-- ============================================================

local chase: CameraRig? = nil
local inFirstPerson = false

-- Crouch switches the camera when it's let go without a seat's number,
-- so changing seats leaves the camera as it was.
crouch.pressed:connect(function()
    pickedSeat = false
end)

crouch.released:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat and not pickedSeat then
        inFirstPerson = not inFirstPerson
    end
end)

-- Only whether you ride, and in what, decides the rig: the engine
-- does the following.
local function followChase()
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not vehicle or inFirstPerson then
        if chase then
            chase:destroy()
            chase = nil
        end
        return
    end
    if not chase then
        chase = Cameras.rig(CHASE)
    end
    local rig = chase :: CameraRig
    if rig.follow ~= vehicle then
        rig.follow = vehicle
    end
end

-- ============================================================
-- 3. The horn
-- ============================================================
-- An action of our own, so players can move it in their key settings.
-- Pressing it in a vehicle asks the server to sound the horn, and
-- letting go asks it to stop; the server plays it from the vehicle,
-- so everyone near hears it, and only a driver's horn sounds. We only
-- say "stop" after a "start", so walking around pressing it sends
-- nothing.

local horn = Input.action("vehicles_horn", {
    keys = { "J" },
    buttons = { "RightStick" },
    title = "Horn",
    category = "Vehicles",
})
local isHonking = false

horn.pressed:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat then
        isHonking = true
        Net.send(Shared.Horn, { down = true })
    end
end)

horn.released:connect(function()
    if isHonking then
        isHonking = false
        Net.send(Shared.Horn, { down = false })
    end
end)

-- ============================================================
-- 4. Cruise control
-- ============================================================
-- Another action of our own. Pressing it while you drive asks the
-- server to hold your speed, or to stop; the server decides, and does
-- the holding on the game's tick (server/vehicles.luau, section 4).

local cruise = Input.action("vehicles_cruise", {
    keys = { "Semicolon" },
    buttons = { "DpadDown" },
    title = "Cruise control",
    category = "Vehicles",
})

cruise.pressed:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat then
        Net.send(Shared.Cruise, {})
    end
end)

-- ============================================================
-- 5. The driver's readout
-- ============================================================
-- While you're in a driver's seat, a card in the bottom right corner
-- shows your speed in km/h, big, and a bar of the vehicle's health
-- under "km/h" when it has any. Your weapons are away while you drive,
-- so it sits where the ammo card would. It's drawn like Base's health
-- card (bottom left): the theme's colors and HUD text size, a big bold
-- number and a bar, so the two read as a pair.
--
-- Health is any vehicle's "vehicle_health" value, from 0 to 1, which a
-- damage mod publishes for everyone to read (Base's vehicle_damage
-- does). Without it, there's no bar. A game mode turns the readout off
-- with readout = false in "vehicles:setup"; the server tells us.
--
-- The card only paints when what it shows changes: a whole km/h, or a
-- whole percent of health.

local EDGE = 32 -- pixels from the screen's edges, like Base's cards
local METERS_A_SECOND_IN_KMH = 3.6
local HEALTH_VALUE = "vehicle_health"
local SPEED_UNIT = "km/h"
local HEALTHY_COLOR_BLIND = Color.new(0.0, 0.45, 0.7)
local HURT_COLOR_BLIND = Color.new(0.9, 0.6, 0.0)

local isReadoutOn = true
local readout = { speed = -1, health = -2, isResized = true }

Net.listen(Shared.Readout, function(told)
    isReadoutOn = told.shown
end)

-- Every size follows the game's HUD text, which grows with the screen.
type Sizes = { text: number, number: number, card: number, pad: number, left: number, bar: number, barWidth: number }

local function sized(): Sizes
    local text = UI.getTheme().sizes.hudText
    return {
        text = text,
        number = math.round(text * 1.75),
        card = math.round(text * 3.2),
        pad = math.round(text * 0.45),
        left = math.round(text * 0.9),
        bar = math.max(4, math.round(text * 0.45)),
        barWidth = math.round(text * 5),
    }
end

-- Green while it's in good shape and red when it's low, or blue and
-- orange in a colour-blind mode, like the player's own health.
local function healthFill(share: number): Color
    local isColorBlind = Accessibility.current().colorBlind ~= "off"
    local colors = UI.getTheme().colors
    if share > 0.35 then
        return if isColorBlind then HEALTHY_COLOR_BLIND else colors.green
    end
    return if isColorBlind then HURT_COLOR_BLIND else colors.red
end

-- Where "km/h" and the bar start: past a three-figure speed, so the
-- card doesn't change width as you speed up.
local function unitLeft(): number
    local size = sized()
    return size.left + UI.measure("000", { textSize = size.number, bold = true }) + size.left
end

local function readoutWidth(): number
    local size = sized()
    local hasBar = readout.health >= 0
    local unitWidth = UI.measure(SPEED_UNIT, { textSize = size.text })
    return unitLeft() + (if hasBar then math.max(unitWidth, size.barWidth) else unitWidth) + size.left
end

local function paintBar(paint: Painter, left: number, width: number, color: Color)
    local size = sized()
    paint:rect({ x = left, y = size.card - size.pad - size.bar, width = width, height = size.bar, color = color })
end

local readoutCard = UI.canvas({
    anchor = "bottom_right",
    offset = { x = -EDGE, y = -EDGE },
    width = 200,
    height = 64,
    visible = false,
    draw = function(paint, width, height)
        local theme = UI.getTheme()
        local size = sized()
        local colors = theme.colors
        paint:rect({ width = width, height = height, color = colors.raised, corners = theme.sizes.corner })
        local speed = tostring(readout.speed)
        local _, numberHeight = UI.measure(speed, { textSize = size.number, bold = true })
        paint:text({ text = speed, x = size.left, y = (size.card - numberHeight) / 2, textSize = size.number, bold = true, color = colors.text })
        local left = unitLeft()
        paint:text({ text = SPEED_UNIT, x = left, y = size.pad, textSize = size.text, color = colors.muted })
        if readout.health >= 0 then
            local barWidth = width - left - size.left
            paintBar(paint, left, barWidth, colors.sunken)
            paintBar(paint, left, barWidth * readout.health, healthFill(readout.health))
        end
    end,
})

Events.ScreenResized:connect(function()
    readout.isResized = true
end)

Events.SettingsClosed:connect(function()
    readoutCard:redraw()
end)

-- The vehicle you're driving, or nil as a passenger or on foot.
local function drivenVehicle(): Entity?
    local vehicle = if LocalPlayer:isValid() and LocalPlayer.isAlive then LocalPlayer.seat else nil
    local seat = if vehicle then vehicle.seats[LocalPlayer.seatNumber or 0] else nil
    return if seat and seat.drives then vehicle else nil
end

local function healthShareOf(vehicle: Entity): number
    local value = vehicle:getValue(HEALTH_VALUE)
    return if type(value) == "number" then math.round(math.clamp(value, 0, 1) * 100) / 100 else -1
end

local function showReadout()
    local vehicle = if isReadoutOn then drivenVehicle() else nil
    readoutCard.visible = vehicle ~= nil
    if not vehicle then
        return
    end
    local speed = math.min(999, math.round(vector.magnitude(vehicle.velocity) * METERS_A_SECOND_IN_KMH))
    local health = healthShareOf(vehicle)
    if speed == readout.speed and health == readout.health and not readout.isResized then
        return
    end
    readout.speed, readout.health, readout.isResized = speed, health, false
    readoutCard.width = readoutWidth()
    readoutCard.height = sized().card
    readoutCard:redraw()
end

-- ============================================================
-- 6. Only while you ride
-- ============================================================
-- The camera and the readout look each frame only while you sit in
-- a vehicle. Sitting down (seatChanged) or coming back in one starts
-- the frames, and the first frame on foot puts both away and stops.

local frameListener: Connection? = nil

local function isSeated(): boolean
    return LocalPlayer:isValid() and LocalPlayer.seat ~= nil
end

local function everyFrame()
    followChase()
    showReadout()
    if not isSeated() and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followSeat()
    if isSeated() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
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
-- Joining, or this mod reloading, while riding.
listenToSeat()
