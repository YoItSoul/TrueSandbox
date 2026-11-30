--!strict

local Shared = require("../shared/stun_grenade")

-- A white-out that fades. The stronger the hit, the whiter it starts.
-- How long it takes to fade is the server's to say, since a game mode
-- can change it ("stun_grenade:setup").
Net.listen(Shared.Blinded, function(data)
    local strength = math.clamp(data.strength, 0, 1)
    Looks.flash({ color = Color.new(1, 1, 1, math.min(1, 0.5 + strength)), duration = data.seconds })
end)
