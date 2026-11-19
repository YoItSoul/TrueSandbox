--!strict

local KickingRifle = require("../shared/kicking_rifle")

-- Everyone gets the rifle, in hand.
local function arm(player: ServerPlayer)
    player:giveWeapon(KickingRifle)
    player:equip(KickingRifle)
end

Events.PlayerSpawned:connect(arm)
for _, player in Players.all() do
    arm(player)
end
