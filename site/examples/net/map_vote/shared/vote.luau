--!strict

-- Both ways: a player's game sends its vote, and the server sends the
-- totals to everyone.
local Vote: NetDescriptor<{ choice: number }> = Net.define("map_vote_cast", {
    choice = "number",
})
local Totals: NetDescriptor<{ counts: { number } }> = Net.define("map_vote_totals", {
    counts = "{number}",
})

local CHOICES = { "Meadow", "Foundry", "Warehouse" }

return table.freeze({ Vote = Vote, Totals = Totals, CHOICES = CHOICES })
