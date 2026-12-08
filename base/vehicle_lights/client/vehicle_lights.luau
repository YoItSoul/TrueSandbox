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
-- A flash starts lit the moment the server sets it, and runs on the
-- game's clock, which every player shares. We start counting when we
-- first see the flash, so the click keeps in step with the light (as
-- close as the time the news took to reach us).

local TICK = "vehicle_lights:blinker_tick"
local TOCK = "vehicle_lights:blinker_tock"
local VOLUME = 0.6

local wasLit: boolean? = nil
local started = 0 -- When we first saw this flash, on the game's clock.

-- Whether a flashing light is in the lit part of its flash now.
local function isLitNow(flash: { number }): boolean
    local on, off = flash[1], flash[2]
    return (Timers.now() - started) % (on + off) < on
end

local function blinking(vehicle: Entity): { number }?
    local lights = vehicle.lights
    if not lights then
        return nil
    end
    for _, name in { Names.left, Names.right } do
        local light = lights[name]
        if light and light.on and light.flash then
            return light.flash
        end
    end
    return nil
end

Events.Update:connect(function()
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    local flash = if vehicle then blinking(vehicle) else nil
    if not flash then
        wasLit = nil
        return
    end
    if wasLit == nil then
        started = Timers.now()
    end
    local lit = isLitNow(flash)
    if lit ~= wasLit then
        Sounds.play(if lit then TICK else TOCK, { volume = VOLUME, channel = "effects" })
    end
    wasLit = lit
end)

return {}
