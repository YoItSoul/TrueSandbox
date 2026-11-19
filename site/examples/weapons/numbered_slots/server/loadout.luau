--!strict

local Shared = require("../shared/weapons")

-- Everyone gets Basic Weapons' pistol (on 2) and rifle (on 3), and the welder (on 6).
local function giveLoadout(player: ServerPlayer)
    player:giveWeapon("basic_weapons:pistol_basic")
    player:giveWeapon("basic_weapons:rifle_basic")
    player:giveWeapon(Shared.Welder)
end

Events.PlayerSpawned:connect(giveLoadout)
for _, player in Players.all() do
    giveLoadout(player)
end
