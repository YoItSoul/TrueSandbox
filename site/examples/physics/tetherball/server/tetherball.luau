--!strict

-- A tetherball: tie a ball to the top of a pole, then hit it. collide makes the rope wrap
-- around the pole instead of passing through it.
Entities.spawn("beam_4m", vector.create(0, 2, 0), { frozen = true })
local top = Entities.spawn("cube_25cm", vector.create(0, 3.9, -0.2), { frozen = true })
local ball = Entities.spawn("cube_25cm", vector.create(2, 3.7, -0.2))
Physics.rope(top, ball, { length = 2.3, collide = true })
ball.velocity = vector.create(0, 0, -8)
