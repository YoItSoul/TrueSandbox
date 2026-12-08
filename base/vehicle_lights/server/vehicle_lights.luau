--!strict

-- ============================================================
-- Vehicle lights
-- ============================================================
-- A vehicle's lights are named in its models.toml (see
-- shared/vehicle_lights.luau for the names this mod looks for). The
-- engine draws them, shines them, and flashes them in step on every
-- screen; this mod only says which are on:
--   1. Settings: how fast the blinkers flash, and when they cancel.
--   2. Each vehicle's lights: what's on, and setting only what changed.
--   3. The driver's keys: headlights, blinkers and hazards.
--   4. Brake and reverse lights, from how the vehicle is driven.
--   5. Blinkers that cancel themselves once the turn is done.
--
-- A vehicle without one of the names just doesn't have that light, so
-- this works on any vehicle, and does nothing on one with no lights.
-- ============================================================

local Shared = require("../shared/vehicle_lights")
local Names = Shared.Names

-- ============================================================
-- 1. Settings
-- ============================================================

local settings = {
    blinkSeconds = 0.4, -- How long a blinker stays lit, and then dark, each flash (0.1 to 2).
    cancelDegrees = 45, -- How far the vehicle turns before a blinker can cancel (0 never cancels it, up to 180).
}

-- A game mode changes them. A value that doesn't fit is left as it
-- was, and one line in the log says why.
Messages.takeSettings("vehicle_lights:setup", settings, {
    ranges = {
        blinkSeconds = { min = 0.1, max = 2 },
        cancelDegrees = { min = 0, max = 180 },
    },
})

-- ============================================================
-- 2. Each vehicle's lights
-- ============================================================
-- What this mod wants on, by vehicle. We send the engine only what
-- changed, since setting a flash again restarts nothing but still
-- costs a message to every player.

type Lit = {
    vehicle: ServerEntity,
    head: boolean,
    blinker: string?, -- "left", "right" or "hazard"
    braking: boolean,
    reversing: boolean,
    turned: number, -- Degrees turned the blinker's way since it came on.
    heading: number?, -- Which way the vehicle faced last step, in degrees.
}

local lit: { [number]: Lit } = {}

local function litFor(vehicle: ServerEntity): Lit
    local known = lit[vehicle.id]
    if not known then
        local fresh: Lit = { vehicle = vehicle, head = false, braking = false, reversing = false, turned = 0 }
        lit[vehicle.id] = fresh
        return fresh
    end
    return known
end

Events.EntityRemoved:connect(function(entity)
    lit[entity.id] = nil
end)

local function has(vehicle: ServerEntity, name: string): boolean
    local lights = vehicle.lights
    return lights ~= nil and lights[name] ~= nil
end

-- A flash is how long the light stays on, then off.
local function flash(): { number }
    return { settings.blinkSeconds, settings.blinkSeconds }
end

-- What each light should be, from what we want on.
local function wanted(state: Lit): { [string]: (boolean | { number }) }
    local blinkLeft = state.blinker == "left" or state.blinker == "hazard"
    local blinkRight = state.blinker == "right" or state.blinker == "hazard"
    return {
        [Names.head] = state.head,
        [Names.tail] = state.head,
        [Names.brake] = state.braking,
        [Names.reverse] = state.reversing,
        [Names.left] = if blinkLeft then flash() else false,
        [Names.right] = if blinkRight then flash() else false,
    }
end

local function isSame(light: VehicleLightState, want: boolean | { number }): boolean
    if type(want) == "table" then
        local now = light.flash
        return light.on and now ~= nil and now[1] == want[1] and now[2] == want[2]
    end
    return light.on == want and light.flash == nil
end

-- Sets the lights the vehicle has that aren't as we want them yet.
local function show(vehicle: ServerEntity, state: Lit)
    local lights = vehicle.lights
    if not lights then
        return
    end
    local changes = {}
    local any = false
    for name, want in wanted(state) do
        local light = lights[name]
        if light and not isSame(light, want) then
            changes[name] = want
            any = true
        end
    end
    if any then
        vehicle:setLights(changes)
    end
end

-- ============================================================
-- 3. The driver's keys
-- ============================================================
-- Only whoever sits in a driver's seat switches the lights. The
-- headlights toggle; a blinker key turns that blinker on, or off if
-- it's already on, and the hazards flash both sides.

local function drivenBy(player: ServerPlayer): ServerEntity?
    local seat = player.seat :: ServerEntity?
    local number = player.seatNumber
    if not seat or not number or not seat.isVehicle then
        return nil
    end
    local seats = seat.seats
    return if seats[number] and seats[number].drives then seat else nil
end

Net.listen(Shared.Switch, function(player, request)
    local vehicle = drivenBy(player)
    if not vehicle then
        return
    end
    local state = litFor(vehicle)
    local light = request.light
    if light == "head" and has(vehicle, Names.head) then
        state.head = not state.head
    elseif light == "left" or light == "right" or light == "hazard" then
        state.blinker = if state.blinker == light then nil else light
        state.turned = 0
    end
    show(vehicle, state)
end)

-- ============================================================
-- 4. Brake and reverse lights
-- ============================================================
-- The brake lights come on while the driver pushes against the way the
-- vehicle rolls, or holds the handbrake (jump, in the vehicles mod).
-- The reverse lights come on while they hold back and the vehicle has
-- stopped or rolls backward. Without a driver, both are off.

local ROLLING = 0.5 -- Meters a second.
local PRESSED = 0.1 -- How far a key must be held, out of 1.
local FRONT = vector.create(0, 0, 1) -- Vehicles face +Z.

local function driverOf(vehicle: ServerEntity): ServerPlayer?
    for _, player in Players.all() do
        if player.seat == vehicle and drivenBy(player) == vehicle then
            return player
        end
    end
    return nil
end

local function forwardSpeed(vehicle: ServerEntity): number
    return vector.dot(vehicle.velocity, vehicle:toWorldDirection(FRONT))
end

local function pedals(vehicle: ServerEntity, driver: ServerPlayer?, state: Lit)
    if not driver then
        state.braking = false
        state.reversing = false
        return
    end
    local input = driver.moveInput
    local speed = forwardSpeed(vehicle)
    local against = (speed > ROLLING and input.forward < -PRESSED) or (speed < -ROLLING and input.forward > PRESSED)
    state.braking = against or input.jump
    state.reversing = input.forward < -PRESSED and speed < ROLLING
end

-- ============================================================
-- 5. Blinkers that cancel themselves
-- ============================================================
-- Like a real car's: once the vehicle has turned cancelDegrees the
-- blinker's way and the driver lets the steering go, it switches off.
-- Hazards never cancel.

local function headingOf(vehicle: ServerEntity): number
    local front = vehicle:toWorldDirection(FRONT)
    return math.deg(math.atan2(front.x, front.z))
end

-- Degrees from one heading to the next, the short way round.
local function turnBetween(from: number, to: number): number
    return (to - from + 180) % 360 - 180
end

local function cancelAfterTurn(vehicle: ServerEntity, driver: ServerPlayer?, state: Lit)
    local heading = headingOf(vehicle)
    local last = state.heading
    state.heading = heading
    if not last or (state.blinker ~= "left" and state.blinker ~= "right") then
        return
    end
    -- Facing +Z, a turn to the left swings the front toward +X, which
    -- is a growing heading.
    local turn = turnBetween(last, heading)
    state.turned += if state.blinker == "left" then turn else -turn
    local steering = if driver then math.abs(driver.moveInput.right) else 0
    if settings.cancelDegrees > 0 and state.turned >= settings.cancelDegrees and steering < PRESSED then
        state.blinker = nil
        state.turned = 0
    end
end

-- Every step, for vehicles this mod has switched a light on or that
-- someone drives.
Events.FixedUpdate:connect(function()
    for _, player in Players.all() do
        local vehicle = drivenBy(player)
        if vehicle then
            litFor(vehicle)
        end
    end
    for id, state in lit do
        local vehicle = state.vehicle
        if not vehicle:isValid() then
            lit[id] = nil
            continue
        end
        local driver = driverOf(vehicle)
        pedals(vehicle, driver, state)
        cancelAfterTurn(vehicle, driver, state)
        show(vehicle, state)
    end
end)

return {}
