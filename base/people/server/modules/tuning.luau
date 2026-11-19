--!strict

-- ============================================================
-- Tuning while the game runs
-- ============================================================
-- A game mode can make people quicker or slower with the message
-- "people:tune" { reaction, aim }. Both are multipliers, from 0.25 to
-- 4: 1 is the settings file as written, 2 is twice as slow to react or
-- twice as loose a first aim, 0.5 is twice as sharp. Any left out stay
-- as they were; one out of range is left as it was, and one line in
-- the log names it.

local Settings = require("./settings")

local multipliers = { reaction = 1, aim = 1 }

local SHARPEST, LOOSEST = 0.25, 4
local MULTIPLIER = table.freeze({ min = SHARPEST, max = LOOSEST } :: SettingRange)

Messages.takeSettings("people:tune", multipliers, {
    ranges = { reaction = MULTIPLIER, aim = MULTIPLIER },
})

local Tuning = {}

function Tuning.reactionDelay(): number
    local shortest = Settings.REACTION_SHORTEST * multipliers.reaction
    local longest = Settings.REACTION_LONGEST * multipliers.reaction
    return shortest + math.random() * (longest - shortest)
end

-- How much looser than the settings file a first aim is.
function Tuning.aimMultiplier(): number
    return multipliers.aim
end

return Tuning
