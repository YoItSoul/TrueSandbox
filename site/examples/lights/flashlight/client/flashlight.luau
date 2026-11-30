--!strict

-- A flashlight that follows where you look.
local beam = Lights.spot({ brightness = 3.5, range = 45, angle = 24 })

Events.Update:connect(function()
    beam.position = LocalPlayer.eyePosition
    beam.direction = LocalPlayer.lookDirection
end)
