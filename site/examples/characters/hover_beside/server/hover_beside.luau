--!strict

-- Two robots side by side, facing the camera. The one on the right
-- flies a meter and a half above the ground; the other walks.
local walker = Characters.spawn(vector.create(-1, 0, -4.5), { name = "Walker", model = "bodies:robot" })
walker:lookAt(vector.create(-1, 1.6, 0))

local flyer = Characters.spawn(vector.create(1, 0, -4.5), {
    name = "Flyer",
    model = "bodies:robot",
    hoverHeight = 1.5,
})
flyer:lookAt(vector.create(1, 1.6, 0))
