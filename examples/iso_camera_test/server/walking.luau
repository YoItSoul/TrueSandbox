--!strict

-- ============================================================
-- Click to walk, and what each player is sent
-- ============================================================
-- A click only asks. The server checks the player can walk and the
-- spot isn't too far, then the engine walks them there along the same
-- navigation paths characters use. Pressing a movement key stops it.
--
-- Positions are kept secret: a player's game is only sent people it
-- could see. Seen from above, that would hide people behind a wall
-- who are plainly on screen, so each player is said to see everyone
-- within 30 meters of their character, about what the view shows.
-- ============================================================

local Iso = require("../shared/iso")

local SIGHT = table.freeze({ radius = 30 } :: PlayerSight)

Players.setSecrets({ positions = true })

Events.PlayerSpawned:connect(function(player)
    player.sight = SIGHT
end)

Net.listen(Iso.WalkTo, function(sender, data)
    local isNear = vector.magnitude(data.position - sender.position) <= Iso.FARTHEST_CLICK_METERS
    if sender.isAlive and not sender.isSpectating and isNear then
        sender:moveTo(data.position)
    end
end)
