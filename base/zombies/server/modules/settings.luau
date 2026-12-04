--!strict

-- ============================================================
-- Every number zombies use
-- ============================================================

export type KindRules = {
    health: number,
    walkSpeed: number,
    runSpeed: number,
    attack: string,
    damage: number,
    reach: number,
    attackSeconds: number,
}

-- Each kind: health, walking and running speed (meters a second),
-- the attack it plays, how much it hurts, how far it reaches, and
-- the seconds between attacks. HIT_AT is how far into the attack's
-- clip the hit lands, from 0 to 1.
local KINDS: { [string]: KindRules } = {
    walker = {
        health = 150,
        walkSpeed = 1.1,
        runSpeed = 1.4,
        attack = "ual:Zombie_Scratch",
        damage = 18,
        reach = 1.5,
        attackSeconds = 1.6,
    },
    runner = {
        health = 70,
        walkSpeed = 1.3,
        runSpeed = 5.2,
        attack = "ual:Zombie_Bite",
        damage = 12,
        reach = 1.3,
        attackSeconds = 1.1,
    },
}

return table.freeze({
    -- How often each zombie thinks, in seconds.
    THINK_SECONDS = 0.15,

    -- The side zombies are on. They go for everyone alive who isn't a
    -- zombie: players, soldiers, People.
    SIDE = "zombies",

    -- What a zombie sees and hears. Gunshots carry far, so shooting
    -- brings them in from around the corner.
    SIGHT_RANGE = 30,
    VIEW_ANGLE = 160,
    HEARING_RANGE = 45,
    MEMORY_SECONDS = 20,
    -- Zombies turn slower than people, so you can sidestep one.
    TURN_SPEED = 150,

    -- Light bodies on the ground, so a crowd costs little. They don't
    -- fall or swim, and pushing them doesn't knock them over.
    SIMPLE = true,

    -- Bodies they wear: ordinary people from the licensed Rocketbox
    -- pack, picked at random, or Base's open mannequin without it.
    BODIES = {
        "people_bodies:male_adult_01", "people_bodies:male_adult_02",
        "people_bodies:male_adult_03", "people_bodies:male_adult_04",
        "people_bodies:male_adult_05", "people_bodies:male_adult_06",
        "people_bodies:male_adult_07", "people_bodies:male_adult_08",
        "people_bodies:female_adult_01", "people_bodies:female_adult_02",
        "people_bodies:female_adult_03", "people_bodies:female_adult_04",
        "people_bodies:female_adult_05", "people_bodies:female_adult_06",
    },
    FALLBACK_BODY = "bodies:open_mannequin",

    KINDS = KINDS,
    HIT_AT = 0.45,

    -- A new zombie climbs out of the ground with this clip, and can't
    -- move or attack until it's up.
    RISE_CLIP = "ual:Zombie_Spawn",

    -- With no one to chase, a zombie stands a while, then wanders this
    -- far from where it stands.
    WANDER_RADIUS = 6,
    WANDER_EVERY = { 5, 12 },

    -- A hit flinches the top half for a moment, but doesn't stop it.
    FLINCH_CLIPS = { "ual:Hit_Chest", "ual:Hit_Stomach", "ual:Hit_Shoulder_L", "ual:Hit_Shoulder_R" },
    FLINCH_BONES = { "Chest" },

    -- A zombie past this many in the world isn't spawned.
    MOST_ZOMBIES = 200,
})
