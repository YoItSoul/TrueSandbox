--!strict

-- Three people, each with one of the Face tool's expressions, put on
-- by name the way any server mod can (base/tools/server/modules/faces.luau):
--
--   Messages.post("tools:face", { id = ragdoll.id, preset = "Smiling" })
--
-- These bodies have a jaw and eyes, so an expression opens the mouth
-- and aims the eyes; a body with shape keys gets the whole face.
local FACES = { "Surprised", "Looking left", "Talking" }

for index, name in FACES do
    local person = Entities.spawn("kinemation_weapons:role_player_body", vector.create((index - 2) * 0.5, 0.05, -2.4), {
        ragdoll = true,
        frozen = true,
        rotation = vector.create(0, 180, 0),
    })
    Messages.post("tools:face", { id = person.id, preset = name })
end
