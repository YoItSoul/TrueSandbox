--!strict

-- Two mannequin guards side by side. The one on the right wears the
-- robot's body over their own, the way a mod would put on a jacket:
-- its skinned meshes follow the mannequin's bones as it moves.
local plain = Characters.spawn(vector.create(-0.8, 0, -3), { name = "Plain", model = "bodies:open_mannequin" })
plain:lookAt(vector.create(-0.8, 1.6, 0))

local dressed = Characters.spawn(vector.create(0.8, 0, -3), { name = "Dressed", model = "bodies:open_mannequin" })
dressed:lookAt(vector.create(0.8, 1.6, 0))
dressed:wear("bodies:robot")
