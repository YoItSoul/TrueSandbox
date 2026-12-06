--!strict

-- When the round ends, as the server's Timers.now(), sent to players' games.
local RoundEnds: NetDescriptor<{ at: number }> = Net.define("round_ends", {
    at = "number",
})

return table.freeze({ RoundEnds = RoundEnds })
