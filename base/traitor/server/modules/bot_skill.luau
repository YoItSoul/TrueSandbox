--!strict

-- ============================================================
-- Traitor bots: how well they play
-- ============================================================
-- A server picks how good its bots are:
--
--   Messages.post("traitor:setup", { botSkill = "hard" })
--
-- "easy", "normal" (the start), or "hard". Skill changes how fast a
-- bot reacts, how well it aims, how much it notices, and how bold a
-- traitor bot is. Nothing here lets a bot know more than a person in
-- its place: a hard bot sees a little farther and looks around more
-- often, the way a sharp player does, but never through walls.
-- ============================================================

local Settings = require("./settings")

export type Skill = {
    -- Seconds from first seeing someone to the first shot, give or take
    -- reactionSpread.
    reactionSeconds: number,
    reactionSpread: number,
    -- How far off each shot is, in degrees: always, more for each 10 m
    -- away, more while the bot moves, and more for each 5 m/s the
    -- target moves. Right after it finds a target it's worse, and it
    -- settles over settleSeconds.
    aimDegrees: number,
    rangeDegrees: number,
    movingDegrees: number,
    targetMovingDegrees: number,
    settleSeconds: number,
    -- How fast it can turn, in degrees a second, and whether it steps
    -- side to side in a fight.
    turnDegrees: number,
    strafes: boolean,
    -- How far and how wide it sees, how far it hears (1 is a person's
    -- ears), and how often it glances around while it walks.
    sightMeters: number,
    viewDegrees: number,
    hearing: number,
    glanceSeconds: number,
    -- How often it thinks, in seconds: calm, and in a fight.
    thinkSeconds: number,
    fightThinkSeconds: number,
    -- A traitor's nerve: how early it starts, how soon it tries again
    -- after being seen, how often it lies when accused, and how late in
    -- the round it stops waiting for nobody to be looking.
    blendSeconds: number,
    retrySeconds: number,
    lying: number,
    boldness: number,
}

local SKILLS: { [string]: Skill } = {
    easy = {
        reactionSeconds = 0.75,
        reactionSpread = 0.3,
        aimDegrees = 2.6,
        rangeDegrees = 0.45,
        movingDegrees = 2.5,
        targetMovingDegrees = 1.6,
        settleSeconds = 1.4,
        turnDegrees = 220,
        strafes = false,
        sightMeters = 32,
        viewDegrees = 100,
        hearing = 0.75,
        glanceSeconds = 3.2,
        thinkSeconds = 0.4,
        fightThinkSeconds = 0.2,
        blendSeconds = 55,
        retrySeconds = 20,
        lying = 0.3,
        boldness = 0.3,
    },
    normal = {
        reactionSeconds = 0.45,
        reactionSpread = 0.18,
        aimDegrees = 1.5,
        rangeDegrees = 0.3,
        movingDegrees = 1.6,
        targetMovingDegrees = 1.1,
        settleSeconds = 0.9,
        turnDegrees = 360,
        strafes = true,
        sightMeters = 40,
        viewDegrees = 110,
        hearing = 1,
        glanceSeconds = 2.2,
        thinkSeconds = 0.3,
        fightThinkSeconds = 0.15,
        blendSeconds = 40,
        retrySeconds = 12,
        lying = 0.55,
        boldness = 0.6,
    },
    hard = {
        reactionSeconds = 0.28,
        reactionSpread = 0.1,
        aimDegrees = 0.9,
        rangeDegrees = 0.18,
        movingDegrees = 1,
        targetMovingDegrees = 0.7,
        settleSeconds = 0.55,
        turnDegrees = 540,
        strafes = true,
        sightMeters = 50,
        viewDegrees = 120,
        hearing = 1.2,
        glanceSeconds = 1.5,
        thinkSeconds = 0.25,
        fightThinkSeconds = 0.1,
        blendSeconds = 25,
        retrySeconds = 6,
        lying = 0.75,
        boldness = 0.85,
    },
}

local DEFAULT = "normal"
local settings = Settings.values
local lastGood = settings.botSkill

-- A skill that isn't one of the three is put back, with one line in
-- the log, like any setting that doesn't fit.
Settings.watch(function(names)
    if not table.find(names, "botSkill") then
        return
    end
    if SKILLS[settings.botSkill] then
        lastGood = settings.botSkill
        return
    end
    Log.warn(`traitor:setup ignored botSkill = "{settings.botSkill}": it's "easy", "normal", or "hard"`)
    settings.botSkill = lastGood
end)

local BotSkill = {}

-- The skill bots play with now.
function BotSkill.current(): Skill
    return SKILLS[settings.botSkill] or SKILLS[DEFAULT]
end

return BotSkill
