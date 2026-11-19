--!strict

-- Three dummies of one model (assets/models.toml lists its parts: a hat, a vest, and a pack).
-- The first wears the model's defaults; the others choose parts and colors of their own.
local MODEL = "dressed_dummy"
local OLIVE = Color.fromHex("#4a5a32")

Entities.spawn(MODEL, vector.create(-1, 0, -4), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, 30, 0),
})

Entities.spawn(MODEL, vector.create(0, 0, -4), {
    ragdoll = true,
    frozen = true,
    parts = { hat = "helmet", vest = "vest" },
    partColors = { hat = OLIVE, vest = OLIVE },
})

local hiker = Entities.spawn(MODEL, vector.create(1, 0, -4), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, 140, 0),
})
hiker:setPart("hat", "none")
hiker:setPart("pack", "backpack")
hiker:setPartColor("pack", Color.fromHex("#c03a2b"))
