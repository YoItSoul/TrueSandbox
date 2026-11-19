--!strict

-- An isometric camera over the middle of Training Yard that turns in 90 degree steps.
local rig = Cameras.rig({
    follow = vector.create(0, 0, -4),
    projection = "orthographic",
    size = 14,
    yaw = 45,
    pitch = -35.26,
    distance = 40,
    smoothSeconds = 0.25,
})
Input.action("turn_view", { keys = { "E" } }).pressed:connect(function()
    rig.yaw += 90
end)
