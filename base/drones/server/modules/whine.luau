--!strict

-- ============================================================
-- The minigun's whine
-- ============================================================
-- While the barrels turn, the gun whines: one sound, played over and
-- over, that follows the gun and rises in pitch and volume as the
-- barrels spin up, and falls as they spin down. It stops when they
-- stop, or when the drone is wrecked.
--
-- The drones mod has no whine of its own, so it's quiet until another
-- mod gives it one with "drones:sounds" { whine = "my_mod:whine" }; the
-- licensed build gives a recorded electric motor this way. A mod that
-- loads before this one hears "drones:ready" when it's time to send it.
-- ============================================================

local Drone = require("./drone")

-- Pitch and volume at a standstill and at full spin.
local LOW_PITCH, HIGH_PITCH = 0.55, 1.25
local QUIET, LOUD = 0.15, 0.6
-- How much the spin must change before the sound is changed, as a
-- share of full spin, so a steady spin sends nothing.
local STEP = 0.03

local Whine = {}

local sound: string? = nil
local playing: { [Drone.Drone]: { handle: SoundHandle, share: number } } = {}

Messages.listen("drones:sounds", function(data: any)
    if type(data) == "table" and type(data.whine) == "string" and data.whine ~= "" then
        sound = data.whine
    end
end)

-- Mods loaded before this one hear it's time to send theirs.
Messages.post("drones:ready", nil)

function Whine.stop(drone: Drone.Drone)
    local whine = playing[drone]
    if whine then
        whine.handle:stop()
        playing[drone] = nil
    end
end

-- `share` is how fast the barrels turn, from 0 (still) to 1 (full).
function Whine.update(drone: Drone.Drone, share: number)
    local whine = playing[drone]
    local played = sound
    if share <= 0 or not played or not drone.gun.entity:isValid() then
        Whine.stop(drone)
        return
    end
    if whine and math.abs(whine.share - share) < STEP then
        return
    end
    local pitch = LOW_PITCH + (HIGH_PITCH - LOW_PITCH) * share
    local volume = QUIET + (LOUD - QUIET) * share
    if whine then
        whine.handle.pitch = pitch
        whine.handle.volume = volume
        whine.share = share
        return
    end
    local handle = Sounds.play(played, { position = drone.gun.entity.position, looping = true, pitch = pitch, volume = volume })
    handle:follow(drone.gun.entity)
    playing[drone] = { handle = handle, share = share }
end

return Whine
