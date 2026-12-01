--!strict

-- A guard faces the camera and turns their head (only their head)
-- toward the top crate of a small stack beside them. Their body
-- keeps facing forward.
local guard = Characters.spawn(vector.create(0, 0, -3), { name = "Guard", model = "bodies:robot" })
guard:lookAt(vector.create(0, 1.6, 0))

Entities.spawn("crates:crate_small", vector.create(-1.6, 0.3, -2.6), { frozen = true })
local top = Entities.spawn("crates:crate_small", vector.create(-1.6, 0.9, -2.6), { frozen = true })
Animation.turnHead(guard, top)
