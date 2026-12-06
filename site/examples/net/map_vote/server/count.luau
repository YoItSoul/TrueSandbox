--!strict

-- Each player has one vote, which they can change. The server checks
-- the choice is one of the maps, keeps who voted for what, and sends
-- everyone the new totals.
local Shared = require("../shared/vote")

local votes: { [string]: number } = {}

local function totals(): { number }
    local counts = table.create(#Shared.CHOICES, 0)
    for _, choice in votes do
        counts[choice] += 1
    end
    return counts
end

Net.listen(Shared.Vote, function(player, cast)
    local choice = cast.choice
    if choice ~= math.floor(choice) or choice < 1 or choice > #Shared.CHOICES then
        return
    end
    votes[player.matchId] = choice
    Net.broadcast(Shared.Totals, { counts = totals() })
end)

Events.PlayerLeft:connect(function(player)
    votes[player.matchId] = nil
    Net.broadcast(Shared.Totals, { counts = totals() })
end)

-- Someone who joins mid-vote gets the totals so far.
Players.each(function(player)
    Net.sendTo(Shared.Totals, player, { counts = totals() })
end)
