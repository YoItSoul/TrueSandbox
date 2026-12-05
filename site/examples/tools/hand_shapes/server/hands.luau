--!strict

-- A person, as a ragdoll, holding their hands up, the right one
-- pointing and the left making a peace sign: two of the Finger tool's
-- shapes, put on by name the way any server mod can
-- (base/tools/server/modules/fingers.luau):
--
--   Messages.post("tools:fingers", { id = ragdoll.id, preset = "Fist", side = "r" })
local SHAPES = { { "Point", "Peace" } }
local HANDS_UP: Pose = {
    upperarm_l = vector.create(-20, 0, 0),
    upperarm_r = vector.create(-20, 0, 0),
    lowerarm_l = vector.create(-80, 0, 0),
    lowerarm_r = vector.create(-80, 0, 0),
}

for index, pair in SHAPES do
    local x = (index - 1) * 1.25
    local dummy = Entities.spawn("kinemation_weapons:role_player_body", vector.create(x, 0.05, -2.4), {
        ragdoll = true,
        frozen = true,
        rotation = vector.create(0, 180, 0),
    })
    dummy:setPose(HANDS_UP)
    Messages.post("tools:fingers", { id = dummy.id, preset = pair[1], side = "r" })
    Messages.post("tools:fingers", { id = dummy.id, preset = pair[2], side = "l" })
end
