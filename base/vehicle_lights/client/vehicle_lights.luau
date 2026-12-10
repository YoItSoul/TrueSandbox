--!strict

-- ============================================================
-- Vehicle lights: your keys and the blinker's click
-- ============================================================
-- 1. Keys of our own, so players can move them in their key settings.
--    Pressed in a vehicle, each asks the server to switch a light; the
--    server only listens to the driver.
-- 2. While a blinker flashes, everyone in the vehicle hears the relay
--    click as it comes on and goes off, in step with the light.
-- ============================================================

local Shared = require("../shared/vehicle_lights")
local Names = Shared.Names

-- ============================================================
-- 1. The keys
-- ============================================================
-- The headlights share L with the weapon light, which is put away
-- while you drive. No controller buttons by default, since the D-pad
-- is taken on foot; players can add some in their settings.

local KEYS = {
    { light = "head", name = "vehicle_lights_head", key = "L", title = "Headlights" },
    { light = "left", name = "vehicle_lights_left", key = "Comma", title = "Left blinker" },
    { light = "right", name = "vehicle_lights_right", key = "Period", title = "Right blinker" },
    { light = "hazard", name = "vehicle_lights_hazard", key = "Z", title = "Hazard lights" },
}

for _, each in KEYS do
    local action = Input.action(each.name, { keys = { each.key :: KeyName }, title = each.title, category = "Vehicles" })
    action.pressed:connect(function()
        if LocalPlayer:isValid() and LocalPlayer.seat then
            Net.send(Shared.Switch, { light = each.light })
        end
    end)
end

-- ============================================================
-- 2. The click
-- ============================================================
-- The engine flashes a light on the game's clock, which every player
-- shares, and says whether it shines right now (lit). We click each
-- time a blinker's lit changes, so the click lands with the light.

local TICK = "vehicle_lights:blinker_tick"
local TOCK = "vehicle_lights:blinker_tock"
local VOLUME = 0.6

local wasLit: boolean? = nil

-- The flashing blinker of the vehicle you're in, if one flashes.
local function blinker(vehicle: Entity): VehicleLightState?
    local lights = vehicle.lights
    if not lights then
        return nil
    end
    for _, name in { Names.left, Names.right } do
        local light = lights[name]
        if light and light.on and light.flash then
            return light
        end
    end
    return nil
end

-- Only while you sit in a vehicle: sitting down (seatChanged) starts
-- the frames, and the first frame on foot stops them.
local frameListener: Connection? = nil

local function everyFrame()
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not vehicle and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
    local light = if vehicle then blinker(vehicle) else nil
    if not light then
        wasLit = nil
        return
    end
    if light.lit ~= wasLit then
        Sounds.play(if light.lit then TICK else TOCK, { volume = VOLUME, channel = "effects" })
    end
    wasLit = light.lit
end

local function followSeat()
    if LocalPlayer:isValid() and LocalPlayer.seat and not frameListener then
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
listenToSeat()

return {}
