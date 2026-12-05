--!strict

-- Two crates welded into a step, tagged so your game can find them,
-- and the tool gun in your hands.
local bottom = Entities.spawn("crates:crate_large", vector.create(0, 0.55, -3), { tags = { "build" } })
local top = Entities.spawn("crates:crate_small", vector.create(-0.2, 1.35, -3), { tags = { "build" } })
Physics.weld(bottom, top)
for _, player in Players.all() do
    player:giveWeapon("tools:tool_gun")
end
