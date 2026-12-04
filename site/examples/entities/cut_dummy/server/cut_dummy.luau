--!strict

-- A mannequin ragdoll laid on the ground, then cut at the waist and at its left forearm once it
-- has settled. Cutting a bone takes it and every bone under it off its parent, so the waist cut
-- leaves two pieces (the legs with the hips, and everything above), and the forearm comes off
-- with its hand. Each piece gets a small push so they lie a little apart.
local dummy = Entities.spawn("bodies:open_mannequin", vector.create(0, 0.6, -3), {
    ragdoll = true,
    rotation = vector.create(0, 0, 90),
})

Timers.after(1, function()
    local waist = dummy:getBone("spine_01")
    local forearm = dummy:getBone("lowerarm_l")
    if waist then
        waist:cut()
        waist:push(vector.create(-30, 10, 0))
    end
    if forearm then
        forearm:cut()
        forearm:push(vector.create(0, 1, 1.5))
    end
end)
