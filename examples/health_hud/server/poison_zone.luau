--!strict

local Constants = require("../shared/constants")

local function poisonPlayersInsideZone()
    for _, player in Players.inRadius(Constants.POISON_ZONE_CENTER, Constants.POISON_ZONE_RADIUS) do
        if player.isAlive then
            player:damage(Constants.POISON_DAMAGE)
        end
    end
end

Timers.every(Constants.POISON_INTERVAL_SECONDS, poisonPlayersInsideZone)
