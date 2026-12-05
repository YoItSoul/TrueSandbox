--!strict

-- A crate in front of you, and the tool gun in your hands.
Entities.spawn("crates:crate_large", vector.create(0, 0.55, -3), {})
for _, player in Players.all() do
    player:equip(player:giveWeapon("tools:tool_gun"))
end
