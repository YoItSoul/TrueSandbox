--!strict

-- Two people walk toward the camera. The one on the right folds their arms on layer 1,
-- from the chest up, so their legs keep walking under it.
local walker = Characters.spawn(vector.create(-0.7, 0, -6), { name = "Walker" })
local folded = Characters.spawn(vector.create(0.7, 0, -6), { name = "Folded" })
Animation.play(folded, "ual:Idle_FoldArms_Loop", { layer = 1, bones = { "Chest" }, looping = true })

-- A stroll, slower than the usual walk, so both stay in the picture.
walker.walkSpeed = 1.4
folded.walkSpeed = 1.4
walker:moveTo(vector.create(-0.7, 0, 2))
folded:moveTo(vector.create(0.7, 0, 2))
