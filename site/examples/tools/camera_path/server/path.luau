--!strict

-- A path of four points sweeping round in front of you, each looking
-- toward two crates in the middle, given to you the way the tool gun's Camera path
-- would make it with four clicks.
local MIDDLE = vector.create(0, 0.8, -3)
local SPOTS = {
    vector.create(-3, 1.4, -0.8),
    vector.create(-1.2, 1.8, 0.4),
    vector.create(1.2, 2.1, 0.2),
    vector.create(3, 1.6, -1.2),
}

Entities.spawn("crates:crate_large", MIDDLE - vector.create(0.6, 0.25, 0), {})
Entities.spawn("crates:crate_small", MIDDLE + vector.create(0.5, -0.5, 0.3), {})

local points = {}
for _, spot in SPOTS do
    local look = vector.normalize(MIDDLE - spot)
    for _, number in { spot.x, spot.y, spot.z, look.x, look.y, look.z } do
        table.insert(points, number)
    end
end

for _, player in Players.all() do
    player:equip(player:giveWeapon("tools:tool_gun"))
    Messages.post("tools:camera_path", { matchId = player.matchId, points = points })
end
