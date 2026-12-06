--!strict

-- Everyone moves in Moon mode: a sixth of the gravity, so a jump
-- goes high and comes down slowly. For the picture, a moment after
-- joining each player is lifted 3 m and drifts down.
require("../shared/modes")

Players.each(function(player)
    player.moveMode = "moon"
    Timers.after(1.6, function()
        player:teleport(player.position + vector.create(0, 3, 0))
    end)
end)
