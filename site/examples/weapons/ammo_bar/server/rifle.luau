--!strict

-- Everyone gets Basic Weapons' rifle, with 18 of its 30 rounds left.
local function giveRifle(player: ServerPlayer)
    local rifle = player:giveWeapon("basic_weapons:rifle_basic")
    rifle.ammo = 18
end

Events.PlayerSpawned:connect(giveRifle)
for _, player in Players.all() do
    giveRifle(player)
end
