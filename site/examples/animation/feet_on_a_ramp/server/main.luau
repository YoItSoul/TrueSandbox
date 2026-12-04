--!strict

-- Two people standing across the training yard's ramp, facing down its side. Each foot of the
-- one on the left reaches the slope under it; the one on the right has placement turned off,
-- so it stands as its clip has it: one foot in the ramp, the other in the air.
local RAMP_SIDE = vector.create(1, 0, 0)

local function standAt(spot: vector): Character
    local person = Characters.spawn(spot, { name = "Hiker" })
    person:lookAt(spot + RAMP_SIDE * 5)
    return person
end

standAt(vector.create(-6, 1.5, -6.5))
local stiff = standAt(vector.create(-6, 1.5, -5.5))
Animation.setFootPlacement(stiff, { on = false })
