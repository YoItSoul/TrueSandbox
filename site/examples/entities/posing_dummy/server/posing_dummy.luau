--!strict

-- Two ragdolls of a plain dummy (assets/models.toml says which bones bend and how).
-- One hangs from its head, frozen in the air; the other is dropped and falls over.
local hanging = Entities.spawn("posing_dummy", vector.create(-0.9, 0.9, -4), { ragdoll = true })
local head = hanging:getBone("head")
if head then
    head.frozen = true
end
local hand = hanging:getBone("lowerarm_r")
if hand then
    hand:push(vector.create(-6, 0, 2))
end

Entities.spawn("posing_dummy", vector.create(1.1, 0.3, -3.4), {
    ragdoll = true,
    rotation = vector.create(0, -30, 12),
})
