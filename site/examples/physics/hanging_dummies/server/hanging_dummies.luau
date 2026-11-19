--!strict

-- Joints on a ragdoll's bones: give Physics.weld or Physics.rope a bone instead of an entity, and
-- it holds that bone. One posing dummy hangs from a beam by its right forearm, welded there. The
-- other hangs upside down from a short rope tied to its left shin.
Entities.spawn("beam_4m", vector.create(0, 3.7, -4), { frozen = true, rotation = vector.create(0, 0, 90) })

local hanging = Entities.spawn("posing_dummy", vector.create(-0.9, 1.6, -4), { ragdoll = true })
local hook = Entities.spawn("cube_25cm", vector.create(-1, 3.45, -4), { frozen = true })
local forearm = hanging:getBone("lowerarm_r")
if forearm then
    forearm.position = vector.create(-1, 3.25, -4)
    Physics.weld(forearm, hook)
end

local upsideDown = Entities.spawn("posing_dummy", vector.create(0.9, 3.05, -4), {
    ragdoll = true,
    rotation = vector.create(0, 0, 180),
})
local ring = Entities.spawn("cube_25cm", vector.create(0.9, 3.45, -4), { frozen = true })
local shin = upsideDown:getBone("calf_l")
if shin then
    Physics.rope(shin, ring, { length = 0.35 })
end
