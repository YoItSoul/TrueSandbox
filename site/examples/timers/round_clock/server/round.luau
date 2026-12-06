--!strict

-- The server decides when the round ends, on its own clock, and a
-- timer ends it then. A player's game asks when that is once it's
-- listening, so the answer is never sent before it can be heard.
local Round = require("../shared/round")

local ROUND_SECONDS = 180
local endsAt = Timers.now() + ROUND_SECONDS

Net.listen(Round.AskRound, function(player)
    Net.sendTo(Round.RoundEnds, player, { at = endsAt })
end)
Timers.after(ROUND_SECONDS, function()
    Messages.post("round_clock:round_over")
end)
