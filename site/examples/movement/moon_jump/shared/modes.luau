--!strict

-- Runs on both sides, so players' games predict the mode.
local MOON = Movement.defineMode("moon", {
    gravityScale = 0.16,
    airJumps = 1,
    airControl = 0.6,
    jumpHeight = 2,
})

return table.freeze({ MOON = MOON })
