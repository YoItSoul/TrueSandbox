--!strict

-- Every shape in a row on the ground, each filling for 2 seconds.
local RED = Color.new(1, 0.15, 0.1)
local ORANGE = Color.new(1, 0.5, 0.1)
local ROW = -1

Decals.add({ shape = "circle", position = vector.create(-8, 0, ROW), radius = 1.6, color = RED, fillSeconds = 2 })
Decals.add({ shape = "ring", position = vector.create(-4, 0, ROW), radius = 1.6, color = ORANGE, fillSeconds = 2 })
Decals.add({ shape = "cone", position = vector.create(0, 0, ROW + 1.4), radius = 2.8, spread = 60, color = RED, fillSeconds = 2 })
Decals.add({ shape = "box", position = vector.create(4, 0, ROW), width = 2.4, length = 3, color = ORANGE, fillSeconds = 2 })
Decals.add({ shape = "line", position = vector.create(8, 0, ROW + 1.5), width = 0.8, length = 3, color = RED, fillSeconds = 2 })
