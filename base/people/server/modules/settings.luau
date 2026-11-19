--!strict

-- ============================================================
-- How people behave, in numbers
-- ============================================================
-- Everything about how people behave that's worth tuning lives
-- here, so it's all in one place to read. Don't edit it (the game
-- replaces it when it updates): your mod makes people harder or
-- kinder with messages instead. "people:spawn" takes a morale for
-- each person, and "people:tune" { reaction, aim } makes everyone
-- quicker or slower to react and to aim (server/modules/tuning.luau).

local MORALE: { [string]: number } = {
    complier = 0.15,
    hesitant = 0.45,
    runner = 0.6,
    fighter = 0.85,
    barricaded = 0.95,
    hostage_taker = 0.9,
}

-- Arm poses on top of the kneeling animation, as turns in degrees
-- of the arm bones: hands on the head when someone gives up, hands
-- behind the back once they're cuffed.
local HANDS_ON_HEAD: { [string]: vector } = {
    upperarm_l = vector.create(0, -110, 0),
    upperarm_r = vector.create(0, -110, 0),
    lowerarm_l = vector.create(0, -160, 0),
    lowerarm_r = vector.create(0, -160, 0),
}

local HANDS_BEHIND: { [string]: vector } = {
    upperarm_l = vector.create(0, 20, 50),
    upperarm_r = vector.create(0, 20, 50),
    lowerarm_l = vector.create(0, -70, 0),
    lowerarm_r = vector.create(0, -70, 0),
}

return table.freeze({
    -- How often each person thinks, in seconds.
    THINK_SECONDS = 0.1,

    -- How long someone takes to react after first seeing you.
    REACTION_SHORTEST = 0.35,
    REACTION_LONGEST = 0.8,

    -- How fast people turn, in degrees per second. A person can't
    -- spin around and shoot you faster than a person could.
    TURN_SPEED = 200,

    -- How far people hear a gunshot, a yell, and a door opening, in meters.
    GUNSHOT_RANGE = 40,
    YELL_RANGE = 14,
    DOOR_OPEN_RANGE = 5,

    -- Aiming. A suspect starts out missing by about AIM_ERROR_START
    -- meters and gets closer the longer they watch you, down to
    -- AIM_ERROR_LEAST. AIM_SETTLE_SECONDS is how long that takes.
    AIM_ERROR_START = 0.7,
    AIM_ERROR_LEAST = 0.06,
    AIM_SETTLE_SECONDS = 1.6,

    -- Shooting comes in short bursts.
    BURST_SECONDS = 0.12,
    BURST_GAP_SHORTEST = 0.5,
    BURST_GAP_LONGEST = 1.1,

    -- Morale is how hard someone is to talk down, from 0 to 1. Each
    -- yell can make them give up; each yell that doesn't still wears
    -- them down a little.
    MORALE = MORALE,
    YELL_WEAR = 0.12,
    SURPRISE_BONUS = 0.25,
    HURT_WEAR = 0.3,
    SHOT_NEAR_WEAR = 0.08,

    -- A stun grenade: how close it has to be, how long it stuns,
    -- how much morale it costs, and how much easier yelling gets
    -- while someone is stunned.
    STUN_RANGE = 8,
    STUN_SECONDS = 3,
    STUN_WEAR = 0.35,
    STUNNED_BONUS = 0.3,

    HANDS_ON_HEAD = HANDS_ON_HEAD,
    HANDS_BEHIND = HANDS_BEHIND,


    -- How long kneeling down takes before they settle.
    KNEEL_SECONDS = 1.6,

    -- How far someone runs when they flee.
    FLEE_SHORTEST = 6,
    FLEE_LONGEST = 12,

    -- A fighter who loses sight of you waits this long, then walks
    -- to where they last saw you.
    SEARCH_AFTER = 2.5,

    -- The chance an armed hesitant suspect decides to fight when a
    -- yell doesn't talk them down.
    HESITANT_FIGHT_CHANCE = 0.3,

    -- Some armed suspects (never compliers) only pretend to give up: they kneel but keep
    -- their gun, and get back up to fight after a few seconds unless
    -- someone is close enough to be cuffing them.
    FAKE_SURRENDER_CHANCE = 0.15,
    FAKE_WAIT_SHORTEST = 2,
    FAKE_WAIT_LONGEST = 5,
    FAKE_CLOSE_ENOUGH = 1.8,

    -- Where a hostage kneels: a little in front of the hostage-taker
    -- and a little to their right, so they shield half of the taker
    -- without blocking the taker's own view.
    HOSTAGE_AHEAD = 0.5,
    HOSTAGE_ASIDE = 0.45,

    -- The weapon armed suspects carry.
    SUSPECT_WEAPON = "basic_weapons:pistol_basic",

    -- The bodies people wear: the role player from the licensed weapons
    -- pack, so a role-player never looks like an officer. Without that
    -- pack, the default body.
    BODY_MODELS = { "kinemation_weapons:role_player_body" },
    FALLBACK_BODY = "kinemation_weapons:role_player_body",
})
