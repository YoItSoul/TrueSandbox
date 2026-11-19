--!strict

-- A shelf that holds about 50 kg: a 20 kg board welded to a wall, with two 5 kg crates on it.
-- A third crate hangs under it on a rope that snaps past 15 kg. Put more on and it falls.
local wall = Entities.spawn("wall_2x3m", vector.create(-10, 1.525, -8), { frozen = true })
local board = Entities.spawn("plate_1x1m", vector.create(-10, 1.6, -7.45))
Physics.weld(wall, board, { strength = 50 })

Entities.spawn("crate_small", vector.create(-10.25, 1.88, -7.45))
Entities.spawn("crate_small", vector.create(-9.7, 1.88, -7.3))
local hanging = Entities.spawn("crate_small", vector.create(-10, 0.85, -7.45))
Physics.rope(board, hanging, { length = 0.75, strength = 15 })
