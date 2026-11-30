--!strict

local Shared = require("../shared/light")

-- ============================================================
-- Weapon lights
-- ============================================================
-- Every player whose light is on gets a spotlight from their eyes
-- along where they look. Only your own casts shadows: shadows are
-- the expensive part, and yours are the ones you notice.

local LIGHT_COLOR = Color.new(1, 0.96, 0.9)
local BRIGHTNESS = 3.5
local REACH = 45
local CONE = 24
local FORWARD = 0.35

local switch = Input.action("weapon_light", { keys = { "L" }, title = "Weapon light", category = "Weapons" })
switch.pressed:connect(function()
    Net.send(Shared.Switch, {})
end)

local beams: { [Player]: LightHandle } = {}
local botBeams: { [number]: LightHandle } = {}
local BOT_EYE = vector.create(0, 1.45, 0)
local BOT_PITCH = -0.12

local function beamFor(player: Player): LightHandle
    local beam = beams[player]
    if beam == nil or not beam:isValid() then
        beam = Lights.spot({
            color = LIGHT_COLOR,
            brightness = BRIGHTNESS,
            range = REACH,
            angle = CONE,
            shadows = player == LocalPlayer,
        })
        beams[player] = beam
    end
    return beam
end

local function turnOff(player: Player)
    local beam = beams[player]
    if beam then
        beam:destroy()
        beams[player] = nil
    end
end

-- Bots' lights, from where they stand and the way they face. They
-- don't cast shadows, to keep a crowd of them cheap.
local function aimBotBeams()
    local seen: { [number]: boolean } = {}
    for _, entity in Entities.withTag("bot") do
        if entity:getValue(Shared.VALUE) == true then
            seen[entity.id] = true
            local beam = botBeams[entity.id]
            if beam == nil or not beam:isValid() then
                beam = Lights.spot({ color = LIGHT_COLOR, brightness = BRIGHTNESS, range = REACH, angle = CONE, shadows = false })
                botBeams[entity.id] = beam
            end
            local yaw = math.rad(entity.rotation.y)
            local forward = vector.create(-math.sin(yaw), BOT_PITCH, -math.cos(yaw))
            beam.position = entity.position + BOT_EYE + forward * FORWARD
            beam.direction = forward
        end
    end
    for id, beam in botBeams do
        if not seen[id] then
            beam:destroy()
            botBeams[id] = nil
        end
    end
end

Events.Update:connect(function()
    for _, player in Players.all() do
        if player.isAlive and player:getValue(Shared.VALUE) == true then
            local beam = beamFor(player)
            beam.position = player.eyePosition + player.lookDirection * FORWARD
            beam.direction = player.lookDirection
        else
            turnOff(player)
        end
    end
    for player in beams do
        if not player:isValid() then
            turnOff(player)
        end
    end
    aimBotBeams()
end)
