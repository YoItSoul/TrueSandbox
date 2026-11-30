--!strict

-- The dash mode: walking as usual, plus its own move (shared/moves/dash.luau).
-- It reads one key, the "dash" action, and keeps two numbers for each
-- player: how long until they can dash again, and how long the dash
-- they're in has left. Both sides require this file, so players' games
-- predict the dash.
local DASH = Movement.defineMode("dash", {
    move = "moves/dash",
    keys = { "dash" },
    numbers = { cooldown = 0, dashLeft = 0 },
})

return table.freeze({ DASH = DASH })
