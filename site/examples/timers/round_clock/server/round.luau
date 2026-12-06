--!strict

-- The server decides when the round ends, on its own clock, and a
-- timer ends it then. Every player is told when that is, once:
-- Players.each tells those here now and everyone who joins later.
local Round = require("../shared/round")

local ROUND_SECONDS = 180
local endsAt = Timers.now() + ROUND_SECONDS

Players.each(function(player)
    Net.sendTo(Round.RoundEnds, player, { at = endsAt })
end)
Timers.after(ROUND_SECONDS, function()
    Messages.post("round_clock:round_over")
end)
