--!strict

-- A player's game asks when the round ends, and the server answers
-- with the time as its own Timers.now().
local AskRound: NetDescriptor<{}> = Net.define("round_ask", {})
local RoundEnds: NetDescriptor<{ at: number }> = Net.define("round_ends", {
    at = "number",
})

return table.freeze({ AskRound = AskRound, RoundEnds = RoundEnds })
