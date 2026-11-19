--!strict

-- ============================================================
-- The tool gun: hydraulics
-- ============================================================
-- A hydraulic is a stiff arm between two objects that grows and
-- shrinks on a key. Lasso two objects with the Hydraulic tool and
-- they're joined as firmly as a weld, at the gap between them.
-- Press your key and the arm slides out by the "reach" you picked;
-- let go (or press again, if the key toggles) and it slides back.
-- Lift a ramp, open a drawbridge, punch a crate across the room.
--
-- It's built on Physics.piston: a weld whose `length` we change a
-- little every physics step, so the arm slides instead of jumping.
-- The key comes from the tool menu and is bound with
-- key_binds.luau, like thrusters and winches.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local SHORTEST_REACH = 0.25 -- How far the arm slides out, in meters.
local LONGEST_REACH = 5
local SLOWEST = 0.25 -- How fast it slides, in meters per second.
local FASTEST = 10

-- ============================================================
-- 2. Each player's settings
-- ============================================================

export type HydraulicSettings = { key: string, toggles: boolean, reach: number, speed: number }

local playerSettings = PlayerSettings.new(function(): HydraulicSettings
    return { key = "", toggles = true, reach = 1, speed = 1 }
end)

Net.listen(Shared.HydraulicSettings, function(player, wanted)
    playerSettings.set(player, {
        key = string.sub(wanted.key, 1, 24),
        toggles = wanted.toggles,
        reach = math.clamp(wanted.reach, SHORTEST_REACH, LONGEST_REACH),
        speed = math.clamp(wanted.speed, SLOWEST, FASTEST),
    })
end)

-- ============================================================
-- 3. Making a hydraulic
-- ============================================================
-- Each one remembers its piston, how long it is when closed, how
-- far it reaches, how fast it moves, and whether it should be out.

type Hydraulic = { piston: ServerJoint, closed: number, reach: number, speed: number, isOut: boolean }

local hydraulics: { Hydraulic } = {}

-- `strength` is the Hydraulic tool's Strength, in kilograms (false: it
-- never snaps), from server/modules/strengths.luau.
local function fitHydraulic(owner: ServerPlayer, first: ServerEntity, second: ServerEntity, strength: number | false): ServerJoint
    local settings = playerSettings.of(owner)
    local piston = Physics.piston(first, second, { strength = strength })
    local hydraulic: Hydraulic = {
        piston = piston,
        closed = piston.length or 1,
        reach = settings.reach,
        speed = settings.speed,
        isOut = false,
    }
    table.insert(hydraulics, hydraulic)
    if settings.key ~= "" then
        KeyBinds.bind(owner, settings.key, settings.toggles, function()
            return piston:isValid()
        end, function(active)
            hydraulic.isOut = active
        end)
    end
    return piston
end

-- ============================================================
-- 4. Sliding, every physics step
-- ============================================================
-- Each step the arm moves toward where it should be, at most its
-- speed times the step's length.

Events.FixedUpdate:connect(function(deltaSeconds)
    for index = #hydraulics, 1, -1 do
        local hydraulic = hydraulics[index]
        if not hydraulic.piston:isValid() then
            table.remove(hydraulics, index)
        else
            local length = hydraulic.piston.length or hydraulic.closed
            local wanted = hydraulic.closed + (if hydraulic.isOut then hydraulic.reach else 0)
            local step = math.clamp(wanted - length, -hydraulic.speed * deltaSeconds, hydraulic.speed * deltaSeconds)
            if step ~= 0 then
                hydraulic.piston.length = length + step
            end
        end
    end
end)

return table.freeze({ fitHydraulic = fitHydraulic })
