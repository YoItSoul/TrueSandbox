--!strict

-- A guard faces the camera and turns their head (only their head) to follow
-- a crate that swings from side to side in front of them, low down. Their
-- body keeps facing forward.
local guard = Characters.spawn(vector.create(0, 0, -3), { name = "Guard", model = "bodies:robot" })
guard:lookAt(vector.create(0, 1.6, 0))

local MIDDLE = vector.create(0, 0.6, -2)
local SWING_SECONDS = 3
local crate = Entities.spawn("crates:crate_small", MIDDLE, { frozen = true })
Animation.turnHead(guard, crate)

Timers.every(1 / 60, function()
    local side = math.sin(Timers.now() / SWING_SECONDS * math.pi * 2)
    crate.position = MIDDLE + vector.create(side * 1.3, 0, 0)
end)
