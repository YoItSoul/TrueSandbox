--!strict

-- Two ramps turn back and forth between facing 170 and -170 degrees,
-- 20 degrees apart the short way. The left one lerps the angles and
-- spins 340 degrees the long way round; the right one uses
-- Rotation.blend and turns the short way, through 180.
local FROM, TO = vector.create(0, 170, 0), vector.create(0, -170, 0)
local SECONDS = 1.5

local lerped = Entities.spawn("building_blocks:ramp_2x1m", vector.create(-1.4, 0, -3), { frozen = true })
local blended = Entities.spawn("building_blocks:ramp_2x1m", vector.create(1.4, 0, -3), { frozen = true })

local time = 0
Events.FixedUpdate:connect(function(seconds)
    time += seconds
    -- 0 to 1 and back again, eased in and out.
    local share = (1 - math.cos(time / SECONDS * math.pi)) / 2
    lerped.rotation = vector.lerp(FROM, TO, share)
    blended.rotation = Rotation.blend(FROM, TO, share)
end)
