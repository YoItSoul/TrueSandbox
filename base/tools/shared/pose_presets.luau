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
--
-- The poses after the first four were tuned by eye on a detailed
-- human body. Each is named for what it shows, so they're easy to
-- find, and each poses one side where it has a side (pointing with
-- the right hand): mirror it (M) for the other. Poses that sit,
-- kneel, or crouch bend the legs but leave the body where it was, so
-- move it down to the floor (Shift with Page Down) after.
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
    {
        name = "Standing at ease",
        bones = {
            upperarm_l = vector.create(-5, 0, -37),
            lowerarm_l = vector.create(-20, 0, -37),
            upperarm_r = vector.create(-5, 0, 37),
            lowerarm_r = vector.create(-20, 0, 37),
        },
    },
    {
        name = "Arms out",
        bones = {
            upperarm_l = vector.create(0, 0, 45),
            lowerarm_l = vector.create(0, 0, 45),
            upperarm_r = vector.create(0, 0, -45),
            lowerarm_r = vector.create(0, 0, -45),
        },
    },
    {
        name = "Arms raised",
        bones = {
            upperarm_l = vector.create(0, 0, 115),
            lowerarm_l = vector.create(0, 0, 115),
            upperarm_r = vector.create(0, 0, -115),
            lowerarm_r = vector.create(0, 0, -115),
        },
    },
    {
        name = "Hands up",
        bones = {
            upperarm_l = vector.create(0, 0, 45),
            lowerarm_l = vector.create(0, 0, 135),
            upperarm_r = vector.create(0, 0, -45),
            lowerarm_r = vector.create(0, 0, -135),
        },
    },
    {
        name = "Pointing ahead",
        bones = {
            upperarm_r = vector.create(-72, 0, 45),
            lowerarm_r = vector.create(-72, 0, 45),
        },
    },
    {
        name = "Hands on hips",
        bones = {
            upperarm_l = vector.create(-10, 0, 10),
            upperarm_r = vector.create(-10, 0, -10),
            lowerarm_l = vector.create(0, 0, -65),
            lowerarm_r = vector.create(0, 0, 65),
        },
    },
    {
        name = "Saluting",
        bones = {
            upperarm_r = vector.create(-25, 0, -40),
            lowerarm_r = vector.create(-40, 0, -165),
        },
    },
    {
        name = "Hand to chin",
        bones = {
            upperarm_r = vector.create(-35, 0, 45),
            lowerarm_r = vector.create(-150, 0, 45),
            head = vector.create(8, 0, 0),
        },
    },
    {
        name = "Praying",
        bones = {
            upperarm_l = vector.create(-35, 0, -35),
            lowerarm_l = vector.create(-95, 0, 15),
            upperarm_r = vector.create(-35, 0, 35),
            lowerarm_r = vector.create(-95, 0, -15),
            head = vector.create(15, 0, 0),
        },
    },
    {
        name = "Reaching forward",
        bones = {
            upperarm_l = vector.create(-72, 0, -45),
            lowerarm_l = vector.create(-72, 0, -45),
            upperarm_r = vector.create(-72, 0, 45),
            lowerarm_r = vector.create(-72, 0, 45),
        },
    },
    {
        name = "Walking",
        bones = {
            thigh_l = vector.create(-25, 0, 0),
            calf_l = vector.create(0, 0, 0),
            thigh_r = vector.create(15, 0, 0),
            calf_r = vector.create(35, 0, 0),
            upperarm_l = vector.create(15, 0, -45),
            lowerarm_l = vector.create(0, 0, -45),
            upperarm_r = vector.create(-20, 0, 45),
            lowerarm_r = vector.create(-40, 0, 45),
        },
    },
    {
        name = "Running",
        bones = {
            thigh_l = vector.create(-60, 0, 0),
            calf_l = vector.create(10, 0, 0),
            thigh_r = vector.create(30, 0, 0),
            calf_r = vector.create(100, 0, 0),
            upperarm_l = vector.create(40, 0, -45),
            lowerarm_l = vector.create(-50, 0, -45),
            upperarm_r = vector.create(-35, 0, 45),
            lowerarm_r = vector.create(-110, 0, 45),
        },
    },
    {
        name = "Jumping",
        bones = {
            thigh_l = vector.create(-55, 0, 5),
            calf_l = vector.create(40, 0, 5),
            thigh_r = vector.create(-55, 0, -5),
            calf_r = vector.create(40, 0, -5),
            upperarm_l = vector.create(0, 0, 120),
            lowerarm_l = vector.create(0, 0, 120),
            upperarm_r = vector.create(0, 0, -120),
            lowerarm_r = vector.create(0, 0, -120),
        },
    },
    {
        name = "Kicking",
        bones = {
            thigh_r = vector.create(-85, 0, 0),
            calf_r = vector.create(-85, 0, 0),
            thigh_l = vector.create(5, 0, 0),
            calf_l = vector.create(5, 0, 0),
            upperarm_l = vector.create(0, 0, 45),
            lowerarm_l = vector.create(0, 0, 45),
            upperarm_r = vector.create(20, 0, -10),
            lowerarm_r = vector.create(20, 0, -10),
        },
    },
    {
        name = "Punching",
        bones = {
            upperarm_r = vector.create(-72, 0, 45),
            lowerarm_r = vector.create(-72, 0, 45),
            upperarm_l = vector.create(-50, 0, -35),
            lowerarm_l = vector.create(-150, 0, -35),
            thigh_l = vector.create(-15, 0, 0),
            calf_l = vector.create(-15, 0, 0),
            thigh_r = vector.create(15, 0, 0),
            calf_r = vector.create(30, 0, 0),
        },
    },
    {
        name = "Fighting stance",
        bones = {
            upperarm_l = vector.create(-40, 0, -30),
            lowerarm_l = vector.create(-160, 0, -30),
            upperarm_r = vector.create(-35, 0, 30),
            lowerarm_r = vector.create(-160, 0, 30),
            thigh_l = vector.create(-20, 0, 8),
            calf_l = vector.create(0, 0, 8),
            thigh_r = vector.create(15, 0, -8),
            calf_r = vector.create(35, 0, -8),
        },
    },
    {
        name = "Crouching",
        bones = {
            thigh_l = vector.create(-110, 0, 12),
            calf_l = vector.create(20, 0, 12),
            thigh_r = vector.create(-110, 0, -12),
            calf_r = vector.create(20, 0, -12),
            upperarm_l = vector.create(-30, 0, -35),
            lowerarm_l = vector.create(-90, 0, -35),
            upperarm_r = vector.create(-30, 0, 35),
            lowerarm_r = vector.create(-90, 0, 35),
        },
    },
    {
        name = "Kneeling",
        bones = {
            thigh_l = vector.create(0, 0, 5),
            calf_l = vector.create(90, 0, 5),
            thigh_r = vector.create(0, 0, -5),
            calf_r = vector.create(90, 0, -5),
            upperarm_l = vector.create(0, 0, -40),
            lowerarm_l = vector.create(0, 0, -40),
            upperarm_r = vector.create(0, 0, 40),
            lowerarm_r = vector.create(0, 0, 40),
        },
    },
    {
        name = "Kneeling on one knee",
        bones = {
            thigh_l = vector.create(-90, 0, 5),
            calf_l = vector.create(0, 0, 5),
            thigh_r = vector.create(0, 0, -5),
            calf_r = vector.create(90, 0, -5),
            upperarm_l = vector.create(-20, 0, -45),
            lowerarm_l = vector.create(-60, 0, -45),
            upperarm_r = vector.create(0, 0, 40),
            lowerarm_r = vector.create(0, 0, 40),
        },
    },
    {
        name = "Sitting on a chair",
        bones = {
            thigh_l = vector.create(-90, 0, 5),
            calf_l = vector.create(0, 0, 5),
            thigh_r = vector.create(-90, 0, -5),
            calf_r = vector.create(0, 0, -5),
            upperarm_l = vector.create(-15, 0, -40),
            lowerarm_l = vector.create(-75, 0, -40),
            upperarm_r = vector.create(-15, 0, 40),
            lowerarm_r = vector.create(-75, 0, 40),
        },
    },
    {
        name = "Sitting on the floor",
        bones = {
            thigh_l = vector.create(-85, 0, 6),
            calf_l = vector.create(-85, 0, 6),
            thigh_r = vector.create(-85, 0, -6),
            calf_r = vector.create(-85, 0, -6),
            upperarm_l = vector.create(15, 0, -20),
            lowerarm_l = vector.create(15, 0, -20),
            upperarm_r = vector.create(15, 0, 20),
            lowerarm_r = vector.create(15, 0, 20),
        },
    },
    {
        name = "Dozing in a chair",
        bones = {
            thigh_l = vector.create(-90, 0, 5),
            calf_l = vector.create(-10, 0, 5),
            thigh_r = vector.create(-90, 0, -5),
            calf_r = vector.create(-10, 0, -5),
            upperarm_l = vector.create(-10, 0, -40),
            lowerarm_l = vector.create(-55, 0, -40),
            upperarm_r = vector.create(-10, 0, 40),
            lowerarm_r = vector.create(-55, 0, 40),
            head = vector.create(35, 0, 0),
        },
    },
    {
        name = "Cheering",
        bones = {
            upperarm_l = vector.create(0, 0, 120),
            lowerarm_l = vector.create(0, 0, 140),
            upperarm_r = vector.create(0, 0, -120),
            lowerarm_r = vector.create(0, 0, -140),
            head = vector.create(-15, 0, 0),
        },
    },
    {
        name = "Shrugging",
        bones = {
            upperarm_l = vector.create(-5, 0, -35),
            lowerarm_l = vector.create(-80, 0, -5),
            upperarm_r = vector.create(-5, 0, 35),
            lowerarm_r = vector.create(-80, 0, 5),
            head = vector.create(0, 0, 10),
        },
    },
}

return table.freeze({ PRESETS = PRESETS })
