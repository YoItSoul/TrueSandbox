--!strict

require("../shared/magnet")

-- The tool gun out, as a player has it before pressing E for the tool menu.
for _, player in Players.all() do
    player:equip(player:giveWeapon("tools:tool_gun"))
end
