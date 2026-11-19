--!strict

-- A pulley: the heavy block drops and lifts the light one.
local wheel = Entities.spawn("cube_50cm", vector.create(0, 4, 0), { frozen = true })
local heavy = Entities.spawn("cube_50cm", vector.create(-0.6, 2, 0))
local light = Entities.spawn("cube_25cm", vector.create(0.6, 2, 0))
Physics.rope(heavy, light, { over = wheel })
