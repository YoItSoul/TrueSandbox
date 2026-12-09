--!strict

-- Each player gets a pistol in hand, so there's ammo to count. Players who spawned before this
-- mod loaded get theirs right away.
local function givePistol(player: ServerPlayer)
    player:equip(player:giveWeapon("basic_weapons:pistol_basic"))
end

Events.PlayerSpawned:connect(givePistol)
for _, player in Players.all() do
    givePistol(player)
end
