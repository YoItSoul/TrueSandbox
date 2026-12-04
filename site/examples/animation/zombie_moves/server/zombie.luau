--!strict

-- Two people walk toward the camera. The one on the right moves on the shamble;
-- the one on the left keeps the usual walk.
local SHAMBLE = require("../shared/moves")

local walker = Characters.spawn(vector.create(-0.7, 0, -6), { name = "Walker" })
local zombie = Characters.spawn(vector.create(0.7, 0, -6), { name = "Zombie" })
Animation.setMoves(zombie, SHAMBLE)

-- A stroll, slower than the usual walk, so both stay in the picture.
walker.walkSpeed = 1.4
zombie.walkSpeed = 1.4
walker:moveTo(vector.create(-0.7, 0, 2))
zombie:moveTo(vector.create(0.7, 0, 2))
