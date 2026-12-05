--!strict

-- Five people, each in one of the Pose tool's built-in poses, put on
-- by name the way any server mod can (base/tools/server/modules/posing.luau):
--
--   Messages.post("tools:pose", { id = ragdoll.id, preset = "Sitting" })
local POSES = { "Hands on hips", "Hand to chin", "Pointing ahead", "Running", "Cheering" }

for index, name in POSES do
    local person = Entities.spawn("kinemation_weapons:role_player_body", vector.create((index - 3) * 1.4, 0.05, -2.4), {
        ragdoll = true,
        frozen = true,
        rotation = vector.create(0, 180, 0),
    })
    Messages.post("tools:pose", { id = person.id, preset = name })
end
