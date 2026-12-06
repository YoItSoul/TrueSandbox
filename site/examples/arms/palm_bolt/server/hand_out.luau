--!strict

-- Everyone holds Base's hand, so their own arms show.
local function giveHand(player: ServerPlayer)
    player:giveWeapon("hand:hand")
    player:equip("hand:hand")
end

Events.PlayerSpawned:connect(giveHand)
for _, player in Players.all() do
    giveHand(player)
end
