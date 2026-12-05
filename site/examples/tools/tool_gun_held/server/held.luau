--!strict

-- Everyone gets Base's tool gun, in hand.
local function arm(player: ServerPlayer)
    player:giveWeapon("tools:tool_gun")
    player:equip("tools:tool_gun")
end

Events.PlayerSpawned:connect(arm)
for _, player in Players.all() do
    arm(player)
end
