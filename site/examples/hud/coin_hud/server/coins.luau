--!strict

-- The server keeps each player's coins as a value on the player that only they can see.
local Coins = require("../shared/coins")

Players.each(function(player)
    player:setValue(Coins.KEY, Coins.STARTING, { visibleTo = "owner" })
end)

-- A kill pays the player who made it. The attacker can be a character, which has no coins.
Events.PlayerDied:connect(function(player, hit)
    local killer = if hit then hit.attacker else nil
    if killer and killer ~= player and typeof(killer) == "ServerPlayer" then
        local paid = killer :: ServerPlayer
        paid:setValue(Coins.KEY, paid:getValue(Coins.KEY, 0) + Coins.PER_KILL, { visibleTo = "owner" })
    end
end)
