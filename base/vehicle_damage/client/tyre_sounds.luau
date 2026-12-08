--!strict

-- ============================================================
-- A hurt tyre's sounds, on each player's own game
-- ============================================================
-- A flat tyre's loose rubber slaps the road once a turn, and a bare
-- rim grinds. Both come from what every game already knows about each
-- wheel near it, its tyre and how fast it turns (turnsPerSecond), so
-- nothing more is sent over the network.
--
-- The flap loop has six slaps a second. Its pitch is bent so the slaps
-- keep up with the wheel: twice as fast a wheel, twice the pitch. Each
-- loop follows its wheel, and grows louder the faster it turns. A
-- wheel that has stopped is quiet.
-- ============================================================

local FLAP = "vehicle_damage:tyre_flap"
local GRIND = "vehicle_damage:rim_grind"
local LOOP_SLAPS = 6 -- slaps a second in the flap loop at pitch 1
local QUIETEST_TURNS = 0.5 -- below this many turns a second, no sound
local LOUDEST_TURNS = 8 -- full volume from this many
local REACH = 40 -- meters
local LOWEST_PITCH = 0.1
local HIGHEST_PITCH = 4

type Playing = { sound: SoundHandle, name: string }

local vehicles: { [number]: Entity } = {}
local playing: { [string]: Playing } = {} -- by "<vehicle id>:<wheel>"

local function stopVehicle(id: number)
    local prefix = `{id}:`
    for key, each in playing do
        if string.sub(key, 1, #prefix) == prefix then
            each.sound:stop()
            playing[key] = nil
        end
    end
end

Events.EntityStreamedIn:connect(function(entity)
    if entity.isVehicle then
        vehicles[entity.id] = entity
    end
end)

Events.EntityStreamedOut:connect(function(id)
    if vehicles[id] then
        stopVehicle(id)
        vehicles[id] = nil
    end
end)

-- Which loop a wheel should make, if any.
local function wantedFor(wheel: VehicleWheelState, turns: number): string?
    if turns < QUIETEST_TURNS then
        return nil
    end
    if wheel.tyre == "flat" then
        return FLAP
    end
    return if wheel.tyre == "rim" then GRIND else nil
end

local function pitchFor(name: string, turns: number): number
    local pitch = if name == FLAP then turns / LOOP_SLAPS else 0.7 + turns * 0.04
    return math.clamp(pitch, LOWEST_PITCH, HIGHEST_PITCH)
end

local function soundWheel(vehicle: Entity, index: number, wheel: VehicleWheelState)
    local key = `{vehicle.id}:{index}`
    local turns = math.abs(wheel.turnsPerSecond)
    local wanted = wantedFor(wheel, turns)
    local current = playing[key]
    if current and current.name ~= wanted then
        current.sound:stop()
        playing[key] = nil
        current = nil
    end
    if not wanted then
        return
    end
    local at = vehicle:toWorld(wheel.position)
    local volume = math.clamp(turns / LOUDEST_TURNS, 0.2, 1)
    local pitch = pitchFor(wanted, turns)
    if not current then
        local sound = Sounds.play(wanted, { position = at, looping = true, reach = REACH, volume = volume, pitch = pitch, channel = "effects" })
        playing[key] = { sound = sound, name = wanted }
        return
    end
    current.sound.position = at
    current.sound.volume = volume
    current.sound.pitch = pitch
end

Events.Update:connect(function()
    for id, vehicle in vehicles do
        if not vehicle:isValid() then
            stopVehicle(id)
            vehicles[id] = nil
            continue
        end
        for index, wheel in vehicle.wheels or {} do
            soundWheel(vehicle, index, wheel)
        end
    end
end)

return {}
