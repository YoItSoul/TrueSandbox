--!strict

-- Two door-sized walls, with a small block slid at each. The right
-- wall is a ghost, so its block slides straight through; the left
-- block stops against its wall.
local function wall(x: number): ServerEntity
    return Entities.spawn("building_blocks:plate_1x2m", vector.create(x, 1, -2.5), {
        frozen = true,
        rotation = vector.create(90, 0, 0),
    })
end

wall(-1)
local ghost = wall(1)
ghost.ghost = true

Timers.after(0.4, function()
    for _, x in { -1, 1 } do
        local block = Entities.spawn("building_blocks:cube_25cm", vector.create(x, 0.15, -0.5))
        block.velocity = vector.create(0, 0, -10)
    end
end)
