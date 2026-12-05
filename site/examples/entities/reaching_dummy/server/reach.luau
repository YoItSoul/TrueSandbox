--!strict

-- A mannequin facing the camera rests its right hand on top of a stack
-- of three blocks in front of its shoulder, and steps its left foot up
-- onto a block, its knee forward. reachLimb bends each arm and leg to
-- get the hand or foot there.
local TOWARD_CAMERA = vector.create(0, 0, -1)

local dummy = Entities.spawn("bodies:open_mannequin", vector.create(0, 0.05, -2.4), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, 180, 0),
})

local function block(at: vector)
    Entities.spawn("building_blocks:cube_50cm", at, { frozen = true })
end

Timers.after(0.2, function()
    local hand = (dummy:getBone("hand_r") :: ServerEntityBone).position
    local foot = (dummy:getBone("foot_l") :: ServerEntityBone).position
    local side = vector.normalize(vector.create(hand.x - dummy.position.x, 0, 0))

    local handTarget = vector.create(hand.x + side.x * 0.15, 1.53, dummy.position.z) + TOWARD_CAMERA * 0.35
    local pillar = handTarget + TOWARD_CAMERA * 0.12
    for level = 0, 2 do
        block(vector.create(pillar.x, 0.25 + level * 0.5, pillar.z))
    end
    dummy:reachLimb("hand_r", handTarget, { pole = handTarget + side * 1.5 - vector.create(0, 0.6, 0), frozen = true })

    local footTarget = vector.create(foot.x, 0.55, dummy.position.z) + TOWARD_CAMERA * 0.4
    block(vector.create(footTarget.x, 0.25, footTarget.z))
    dummy:reachLimb("foot_l", footTarget, { pole = footTarget + vector.create(0, 0.6, 0) + TOWARD_CAMERA, frozen = true })
end)
