--!strict

-- Four posing dummies, each given a whole pose at once. A pose is how far each bone turns from the
-- way the model stands, in degrees, in the body's own space: x is its left side, y is up, and z is
-- the way it faces. A bone the pose leaves out keeps how it sits on the bone above it.
local WAVING: Pose = {
    upperarm_r = vector.create(-10, 0, -80), -- the right arm out to the side,
    lowerarm_r = vector.create(-10, 0, -165), -- its forearm up,
    head = vector.create(0, -12, 0), -- and the head turned toward it
}

local ARMS_CROSSED: Pose = {
    upperarm_l = vector.create(-32, 0, 2),
    upperarm_r = vector.create(-32, 0, -2),
    lowerarm_l = vector.create(0, 22, -100),
    lowerarm_r = vector.create(0, -12, 96),
}

-- The calves aren't in it, so they stay in line with the thighs: legs out straight.
local SITTING_ON_THE_FLOOR: Pose = {
    thigh_l = vector.create(-85, 6, 0),
    thigh_r = vector.create(-85, -6, 0),
    upperarm_l = vector.create(25, 0, 8),
    upperarm_r = vector.create(25, 0, -8),
}

local function posed(at: vector, pose: Pose, options: PoseOptions?)
    local dummy = Entities.spawn("posing_dummy", at, { ragdoll = true, frozen = true })
    dummy:setPose(pose, options)
end

posed(vector.create(-1.6, 0.05, -4.2), WAVING)
posed(vector.create(-0.55, 0.05, -4.2), WAVING, { mirrored = true }) -- the same wave, other hand
posed(vector.create(0.5, 0.05, -4.2), ARMS_CROSSED)
posed(vector.create(1.55, -0.82, -4.6), SITTING_ON_THE_FLOOR) -- low enough to sit on the floor
