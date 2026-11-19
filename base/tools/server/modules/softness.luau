--!strict

-- ============================================================
-- The tool gun: soft bodies and air pressure
-- ============================================================
-- Soft body: whip an object and it turns soft, run by Jolt as a
-- sealed skin with air inside (entity.soft). Right click turns it
-- solid again. The settings come from the tool menu, and they're
-- every setting Jolt uses:
--   pressure   the air inside, in kilopascals above the air outside
--   stiffness  how hard the skin resists stretching, 0 to 1
--   damping    how fast wobbling and motion die down
--   shrinking  how much smaller the skin is at rest (air blows it up)
--   passes     how many times a tick Jolt solves it
--   mass       in kilograms, or 0 to keep the object's own
--
-- Pressure: whip a soft object to pump air in, right click to let
-- some out. A solid object you pump turns soft first.
-- ============================================================

local Shared = require("../../shared/tools")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Limits (the engine refuses anything outside them anyway)
-- ============================================================

local MOST_PRESSURE = 500
local MOST_DAMPING = 100
local MOST_SHRINKING = 0.9
local MOST_PASSES = 100
local MOST_MASS = 100000
local MOST_PUMP = 50
local DEFAULT_PUMP = 5

-- ============================================================
-- 2. Each player's settings
-- ============================================================

export type SoftSettings = {
    pressure: number,
    stiffness: number,
    damping: number,
    shrinking: number,
    passes: number,
    mass: number,
}

local DEFAULTS: SoftSettings = { pressure = 12, stiffness = 1, damping = 0, shrinking = 0.1, passes = 20, mass = 0 }

local softSettings = PlayerSettings.new(function(): SoftSettings
    return table.clone(DEFAULTS)
end)
local pumpSettings = PlayerSettings.new(function(): number
    return DEFAULT_PUMP
end)
local softOf = softSettings.of

-- Never trust a message blindly: every number is kept in its limits.
Net.listen(Shared.SoftSettings, function(player, wanted)
    softSettings.set(player, {
        pressure = math.clamp(wanted.pressure, 0, MOST_PRESSURE),
        stiffness = math.clamp(wanted.stiffness, 0, 1),
        damping = math.clamp(wanted.damping, 0, MOST_DAMPING),
        shrinking = math.clamp(wanted.shrinking, 0, MOST_SHRINKING),
        passes = math.clamp(math.round(wanted.passes), 1, MOST_PASSES),
        mass = math.clamp(wanted.mass, 0, MOST_MASS),
    })
end)

Net.listen(Shared.PressureSettings, function(player, wanted)
    pumpSettings.set(player, math.clamp(wanted.pump, 1, MOST_PUMP))
end)

-- ============================================================
-- 3. The tools
-- ============================================================
-- Setting entity.soft can be refused (players, map pieces, or a
-- world already full of soft objects), so each change is tried
-- with pcall and simply does nothing if it's refused.

local function soften(player: ServerPlayer, object: ServerEntity)
    local settings = softOf(player)
    pcall(function()
        object.soft = {
            pressure = settings.pressure,
            stiffness = settings.stiffness,
            damping = settings.damping,
            shrinking = settings.shrinking,
            passes = settings.passes,
        }
        if settings.mass > 0 then
            object.mass = settings.mass
        end
    end)
end

local function harden(_player: ServerPlayer, object: ServerEntity)
    pcall(function()
        object.soft = false
    end)
end

-- Pumps air in (direction 1) or lets it out (direction -1).
local function pump(player: ServerPlayer, object: ServerEntity, direction: number)
    if object.soft == nil then
        if direction < 0 then
            return
        end
        soften(player, object)
    end
    local now = object.soft
    if now == nil then
        return
    end
    local step = pumpSettings.of(player) * direction
    local pressure = math.clamp((now.pressure or 0) + step, 0, MOST_PRESSURE)
    pcall(function()
        object.soft = { pressure = pressure }
    end)
end

local function pumpIn(player: ServerPlayer, object: ServerEntity)
    pump(player, object, 1)
end

local function letOut(player: ServerPlayer, object: ServerEntity)
    pump(player, object, -1)
end

return table.freeze({
    soften = soften,
    harden = harden,
    pumpIn = pumpIn,
    letOut = letOut,
})
