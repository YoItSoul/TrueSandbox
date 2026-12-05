--!strict

-- A mannequin ragdoll with its hands up in front, the right one pointing: the index
-- finger straight, the other three curled in, and the thumb tucked
-- across. Finger bones are drawn bones, so each turns around its own
-- axes: on our bodies, a finger curls in around its own -z, and the
-- thumb around its own -y. The left hand makes a fist.
local CURLS: { [string]: number } = { middle = 95, ring = 95, pinky = 95 }
local SHARES = { 0.9, 1, 0.75 } -- how much of the curl each of a finger's bones takes

local dummy = Entities.spawn("bodies:open_mannequin", vector.create(0, 0.05, -2.4), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, 180, 0),
})

local pose: Pose = {
    upperarm_r = vector.create(-20, 0, 0),
    lowerarm_r = vector.create(-80, 0, 0),
    upperarm_l = vector.create(-20, 0, 0),
    lowerarm_l = vector.create(-80, 0, 0),
}
for joint = 1, 3 do
    for finger, curl in CURLS do
        pose[`{finger}_0{joint}_r`] = vector.create(0, 0, -curl * SHARES[joint])
    end
    for _, finger in { "index", "middle", "ring", "pinky" } do
        pose[`{finger}_0{joint}_l`] = vector.create(0, 0, -95 * SHARES[joint])
    end
    pose[`thumb_0{joint}_r`] = vector.create(0, -55 * ({ 0.35, 0.6, 0.8 })[joint], 0)
    pose[`thumb_0{joint}_l`] = vector.create(0, -60 * ({ 0.35, 0.6, 0.8 })[joint], 0)
end
dummy:setPose(pose)
