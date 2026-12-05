--!strict

-- Two shelves on legs, with a crate dropped on each. The right crate
-- and its shelf share a collision group, so the crate falls through
-- the shelf to the ground. The left one lands on its shelf.
local function shelf(x: number): ServerEntity
    for _, side in { -0.9, 0.9 } do
        Entities.spawn("building_blocks:beam_1m", vector.create(x + side, 0.5, -4), { frozen = true })
    end
    return Entities.spawn("building_blocks:plate_2x2m", vector.create(x, 1.05, -4), { frozen = true })
end

local solid = shelf(-1.6)
local passing = shelf(1.6)
passing.collisionGroup = "passing"

Timers.after(0.6, function()
    Entities.spawn("crates:crate_small", vector.create(solid.position.x, 2.6, -4))
    local crate = Entities.spawn("crates:crate_small", vector.create(passing.position.x, 2.6, -4))
    crate.collisionGroup = "passing"
end)
