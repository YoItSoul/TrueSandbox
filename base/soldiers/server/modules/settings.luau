--!strict

-- ============================================================
-- How soldiers fight, in numbers
-- ============================================================
-- Everything worth tuning lives here, so it's all in one place to
-- read. Don't edit it (the game replaces it when it updates): your mod
-- asks for soldiers with messages instead (see the README).

-- How each side looks. With the licensed Soldier 03 pack, soldiers
-- wear its soldier in these parts, tinted all over in their side's
-- color. Without it they wear Base's open mannequin, tinted the same
-- way, so the two sides still look different.
local SOLDIER_BODY = "soldier_03:soldier"
local MANNEQUIN_BODY = "bodies:open_mannequin"

-- The Soldier 03 parts each kind of soldier wears. Friendly soldiers
-- go bareheaded behind glasses with a radio; enemies hide their faces.
-- Each enemy tactic also dresses for its job: the sneaker travels
-- light, the rifleman carries a pack for the long wait.
local OUTFITS: { [string]: { [string]: string } } = {
    friendly = { face = "none", helmet_mount = "none", bag = "back_bag" },
    assault = { face = "balaclava", glasses = "none", bag = "none" },
    flanker = { face = "balaclava", glasses = "none", helmet_mount = "none", armor = "none" },
    sneaker = { top = "pullover", trousers = "plain", face = "balaclava", glasses = "none", armor = "none", pouches = "none", radio = "none", helmet = "none", headphones = "none", helmet_mount = "none", bag = "none" },
    rifleman = { face = "balaclava", glasses = "none", helmet_mount = "light", bag = "backpack" },
}

-- Every Soldier 03 part a side's color goes on.
local CLOTHES = { "top", "trousers", "armor", "pouches", "helmet", "headphones", "helmet_mount", "face", "glasses", "bag", "gloves", "shoes" }

local COLORS: { [string]: Color } = {
    friendly = Color.new(0.5, 0.6, 0.38),
    enemy = Color.new(0.42, 0.16, 0.14),
}

-- The open mannequin's colors are blue, black, and white, so the
-- tint goes over all three: friendly soldiers stay blue-green, and
-- enemies turn red where it was white and dark where it was blue.
local MANNEQUIN_COLORS: { [string]: Color } = {
    friendly = Color.new(0.6, 0.95, 0.75),
    enemy = Color.new(1, 0.3, 0.25),
}

-- The gun each kind of soldier carries.
local WEAPONS: { [string]: string } = {
    friendly = "basic_weapons:rifle_basic",
    assault = "basic_weapons:rifle_basic",
    flanker = "basic_weapons:rifle_basic",
    sneaker = "basic_weapons:pistol_basic",
    rifleman = "basic_weapons:rifle_basic",
}

-- What each kind is called, over their heads and in the spawn menu.
local NAMES: { [string]: string } = {
    friendly = "Friendly soldier",
    assault = "Assault soldier",
    flanker = "Flanker",
    sneaker = "Sneaker",
    rifleman = "Rifleman",
}

return table.freeze({
    -- How often each soldier thinks, in seconds.
    THINK_SECONDS = 0.1,

    -- The sides soldiers are on (character.side), and the squads they
    -- share what they see with. Players are on "players". Both kinds
    -- of soldier fight "zombies" too.
    FRIENDLY_SIDE = "allied_soldiers",
    ENEMY_SIDE = "enemy_soldiers",
    FRIENDLY_SQUAD = "allied_soldiers",
    ENEMY_SQUAD = "enemy_soldiers",
    ALSO_ENEMIES = { "zombies" },

    -- What a soldier sees and hears, and how long it remembers someone
    -- it lost sight of.
    SIGHT_RANGE = 60,
    VIEW_ANGLE = 120,
    HEARING_RANGE = 40,
    MEMORY_SECONDS = 25,

    -- Fair play, the same as People's suspects: a soldier takes a moment
    -- to react to someone it first sees, turns at human speed (degrees a
    -- second), and its aim starts loose and settles the longer it
    -- watches. AIM_ERROR_START and AIM_ERROR_LEAST are in meters at the
    -- target; AIM_SETTLE_SECONDS is how long settling takes. Moving
    -- makes its aim looser by MOVING_AIM.
    REACTION_SHORTEST = 0.35,
    REACTION_LONGEST = 0.8,
    TURN_SPEED = 220,
    AIM_ERROR_START = 0.8,
    AIM_ERROR_LEAST = 0.08,
    AIM_SETTLE_SECONDS = 1.8,
    MOVING_AIM = 1.8,

    -- Shooting comes in short bursts, with a pause between them.
    BURST_SECONDS = 0.25,
    BURST_GAP_SHORTEST = 0.5,
    BURST_GAP_LONGEST = 1.2,

    -- Health, and how much ammo a soldier keeps in reserve. It never
    -- runs out, but it has to reload.
    HEALTH = 100,
    RESERVE_AMMO = 300,

    -- Assault: runs straight at you, firing whenever it sees you, and
    -- stops to fight once it's this close.
    ASSAULT_CLOSE = 7,

    -- Flanker: goes round to your side or back, this far from you,
    -- at least FLANK_ANGLE degrees from where you look. It plans again
    -- when you've moved this far from where it planned, or when it
    -- couldn't get there in time, and it fights back at once if it's
    -- caught on the way. Once there, it closes in like an assault.
    -- Before it picks a side, it takes up to SIZE_UP_SECONDS turning
    -- to see which way you face, if its squad hasn't seen you.
    SIZE_UP_SECONDS = 1,
    FLANK_DISTANCE = 11,
    FLANK_ANGLE = 100,
    FLANK_REPLAN_DISTANCE = 6,
    FLANK_GIVE_UP_SECONDS = 20,

    -- Sneaker: crouches and moves in only while you aren't looking its
    -- way (inside LOOKED_AT_ANGLE degrees of where you look, with
    -- nothing between you). Looked at, it freezes, and if you keep
    -- looking for SPOTTED_SECONDS it knows it's been seen and fights.
    -- It only shoots once it's this close, unless it's been spotted
    -- or hurt.
    LOOKED_AT_ANGLE = 35,
    SPOTTED_SECONDS = 2.5,
    STRIKE_DISTANCE = 6,

    -- Rifleman: finds cover within COVER_SEARCH meters, a spot where it
    -- is hidden to the chest crouching but can see you standing, and
    -- holds there. It looks for it along COVER_RAYS lines from your eyes,
    -- fanned across the ground around it.
    -- It stands to fire for PEEK_SECONDS, then ducks for DUCK_SECONDS.
    -- When it loses sight of you, it keeps firing at the spot it last
    -- saw you for SUPPRESS_SECONDS so you stay down, with its aim
    -- SUPPRESS_AIM times looser.
    COVER_SEARCH = 10,
    COVER_RAYS = 24,
    PEEK_SECONDS = 2.5,
    DUCK_SECONDS = 1.5,
    SUPPRESS_SECONDS = 6,
    SUPPRESS_AIM = 2.5,

    -- Friendly soldiers follow the player who spawned them, keeping
    -- FOLLOW_CLOSE to FOLLOW_FAR meters back, and running past
    -- FOLLOW_RUN. Pressing use on one tells it to hold where it
    -- stands, or to follow you again. They fight what they see, but
    -- never chase further than LEASH meters from whom they follow or
    -- where they hold.
    FOLLOW_CLOSE = 2.5,
    FOLLOW_FAR = 4.5,
    FOLLOW_RUN = 9,
    LEASH = 14,

    -- How far a soldier looks for a reachable spot when it plans a
    -- route, in meters.
    REACH_SEARCH = 3,

    SOLDIER_BODY = SOLDIER_BODY,
    MANNEQUIN_BODY = MANNEQUIN_BODY,
    OUTFITS = OUTFITS,
    CLOTHES = CLOTHES,
    COLORS = COLORS,
    MANNEQUIN_COLORS = MANNEQUIN_COLORS,
    WEAPONS = WEAPONS,
    NAMES = NAMES,
})
