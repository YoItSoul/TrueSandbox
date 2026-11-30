--!strict

local Modes = require("../shared/modes")

-- Everyone dashes: each player is switched to the mode as they spawn.
Events.PlayerSpawned:connect(function(player)
    player.moveMode = Modes.DASH
end)
