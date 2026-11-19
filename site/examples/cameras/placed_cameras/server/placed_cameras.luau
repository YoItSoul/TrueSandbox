--!strict

-- A small film set: a dummy waving close up, another far behind with its arms crossed, and two
-- cameras. Any entity with `camera` settings is a camera; these use the tool gun's camera model.
-- The shot camera (tagged "shot") looks at the waving dummy's chest through a 45 degree lens,
-- focused on it, so what's farther off blurs. client/placed_cameras.luau looks through it.
local WAVING: Pose = {
    upperarm_r = vector.create(-10, 0, -80),
    lowerarm_r = vector.create(-10, 0, -165),
    head = vector.create(0, -12, 0),
}
local ARMS_CROSSED: Pose = {
    upperarm_l = vector.create(-32, 0, 2),
    upperarm_r = vector.create(-32, 0, -2),
    lowerarm_l = vector.create(0, 22, -100),
    lowerarm_r = vector.create(0, -12, 96),
}

local function posed(at: vector, turned: number, pose: Pose)
    local dummy = Entities.spawn("posing_dummy", at, {
        ragdoll = true,
        frozen = true,
        rotation = vector.create(0, turned, 0),
    })
    dummy:setPose(pose)
end

-- The turn that points a camera's front (-Z) from one point at another.
local function aimed(from: vector, toward: vector): vector
    local look = vector.normalize(toward - from)
    return vector.create(math.deg(math.asin(look.y)), math.deg(math.atan2(-look.x, -look.z)), 0)
end

local function camera(at: vector, toward: vector, settings: CameraLens, tags: { string })
    Entities.spawn("tools:tool_camera", at, {
        frozen = true,
        rotation = aimed(at, toward),
        camera = settings,
        tags = tags,
    })
end

local waving = vector.create(-0.3, 0.05, -2.8)
posed(waving, 15, WAVING)
posed(vector.create(1.6, 0.05, -8.5), -20, ARMS_CROSSED)

local shotAt = vector.create(0.5, 1.2, 0.6)
local chest = waving + vector.create(0, 1.05, 0)
local toChest = vector.magnitude(chest - shotAt)
camera(shotAt, chest, { fieldOfView = 45, focus = toChest, blur = 0.15 }, { "shot" })
camera(vector.create(1.0, 1.25, -3.6), chest, { fieldOfView = 60 }, {})
