--!strict

-- A gravity well over the pile of crates. One push is a single kick, so the well pulls a little
-- every physics tick (60 a second), and the pulls add up to a steady drag toward it.
local WELL = vector.create(0, 2.5, -6)

Events.FixedUpdate:connect(function()
    Physics.push({ position = WELL, radius = 6, strength = -2, falloff = false })
end)
