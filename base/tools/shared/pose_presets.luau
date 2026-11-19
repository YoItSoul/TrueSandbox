--!strict

-- ============================================================
-- The tool gun: Pose's built-in poses
-- ============================================================
-- Each pose here is plain data: a name, and how far each bone
-- turns from where it sits in the model's own pose, in degrees.
-- They're measured in the body's own space: x is its left side,
-- y is up, and z is the way it faces. So (-90, 0, 0) on a thigh
-- swings it forward until it points the way the body faces, and
-- (0, 0, 90) on the left upper arm raises it out to the side.
--
-- A bone a pose leaves out keeps how it sits on the bone above
-- it, so a hand follows its forearm. Names a ragdoll doesn't
-- have are skipped, so these fit any skeleton with these bones'
-- names (the posing dummy's, and bodies named the same way).
--
-- `tipsBack` turns the whole body back around its own side, in
-- degrees, after the bones are posed: 90 lies it on its back.
--
-- Players save their own in the game: P with a ragdoll picked
-- (client/modules/pose_library.luau).
-- ============================================================

export type Preset = {
    name: string,
    bones: { [string]: vector },
    tipsBack: number?,
}

local PRESETS: { Preset } = {
    {
        name = "Sitting",
        bones = {
            thigh_l = vector.create(-85, 6, 0),
            thigh_r = vector.create(-85, -6, 0),
            calf_l = vector.zero,
            calf_r = vector.zero,
            upperarm_l = vector.create(-12, 0, 2),
            upperarm_r = vector.create(-12, 0, -2),
            lowerarm_l = vector.create(-55, 0, -18),
            lowerarm_r = vector.create(-55, 0, 18),
            head = vector.create(8, 0, 0),
        },
    },
    {
        name = "Lying",
        bones = {
            upperarm_l = vector.create(0, 0, 18),
            upperarm_r = vector.create(0, 0, -18),
            lowerarm_l = vector.create(-10, 0, 12),
            lowerarm_r = vector.create(-10, 0, -12),
            thigh_l = vector.create(0, 0, 5),
            thigh_r = vector.create(0, 0, -5),
            calf_l = vector.create(0, 0, 3),
            calf_r = vector.create(0, 0, -3),
            head = vector.create(0, 20, 0),
        },
        tipsBack = 90,
    },
    {
        name = "Arms crossed",
        bones = {
            upperarm_l = vector.create(-32, 0, 2),
            upperarm_r = vector.create(-32, 0, -2),
            lowerarm_l = vector.create(0, 22, -100),
            lowerarm_r = vector.create(0, -12, 96),
        },
    },
    {
        name = "Waving",
        bones = {
            upperarm_r = vector.create(-10, 0, -80),
            lowerarm_r = vector.create(-10, 0, -165),
            head = vector.create(0, -12, 0),
        },
    },
}

return table.freeze({ PRESETS = PRESETS })
