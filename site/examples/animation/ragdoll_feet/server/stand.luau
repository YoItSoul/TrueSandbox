--!strict

-- Two mannequins spawned as ragdolls, both playing the same idle clip:
-- one on the flat, one halfway up a ramp. The server stands each
-- ragdoll's feet on the ground under it, so the one on the ramp has
-- one foot higher than the other, and neither floats or sinks.
Entities.spawn("building_blocks:ramp_2x1m", vector.create(1.2, 0, -3), { frozen = true, rotation = vector.create(0, 90, 0) })
local onRamp = Physics.raycast(vector.create(0.9, 3, -3), vector.create(0, -1, 0), { range = 5 })

local flat = Entities.spawn("bodies:open_mannequin", vector.create(-1.2, 0, -3), { ragdoll = true, frozen = true })
local sloped = Entities.spawn("bodies:open_mannequin", if onRamp then onRamp.point else vector.create(1.2, 0.5, -3), {
    ragdoll = true,
    frozen = true,
})
Animation.play(flat, "ual:Idle_Loop")
Animation.play(sloped, "ual:Idle_Loop")
