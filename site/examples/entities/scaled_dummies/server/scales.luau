--!strict

-- Three mannequins in a row facing the camera. The left one is as it
-- is. The middle one has a big head and big hands, and the right one a
-- tiny head and big feet. Only the drawing changes: each body's
-- physics stays its own size.
local LOOKS: { { [string]: number } } = {
    {},
    { head = 1.8, hand_l = 1.6, hand_r = 1.6 },
    { head = 0.6, foot_l = 1.7, foot_r = 1.7 },
}

for index, scales in LOOKS do
    local dummy = Entities.spawn("bodies:open_mannequin", vector.create((2 - index) * 1.1, 0.05, -2.4), {
        ragdoll = true,
        frozen = true,
        rotation = vector.create(0, 180, 0),
    })
    dummy:setBoneScales(scales)
end
