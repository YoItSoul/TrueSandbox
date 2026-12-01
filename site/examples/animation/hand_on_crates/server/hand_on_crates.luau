--!strict

-- A guard faces the camera and rests their left hand on the top
-- crate of a small stack beside them. Only the arm moves.
local guard = Characters.spawn(vector.create(0, 0, -3), { name = "Guard", model = "bodies:robot" })
guard:lookAt(vector.create(0, 1.6, 0))

Entities.spawn("crates:crate_small", vector.create(0.75, 0.3, -3), { frozen = true })
Entities.spawn("crates:crate_small", vector.create(0.75, 0.9, -3), { frozen = true })
Animation.reach(guard, "left", vector.create(0.55, 1.2, -3))
