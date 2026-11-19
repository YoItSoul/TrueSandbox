--!strict

local camera = Cameras.create({
    position = vector.create(0, 2.5, 6),
    rotation = vector.create(-15, 0, 0),
    fieldOfView = 70,
})
UI.image({
    anchor = "top_right",
    offset = { x = -24, y = 24 },
    camera = camera,
    width = 320,
    height = 180,
})

-- Sweep it slowly from side to side.
local seconds = 0
Events.Update:connect(function(delta)
    seconds += delta
    camera.rotation = vector.create(-15, math.sin(seconds * 0.5) * 40, 0)
end)
