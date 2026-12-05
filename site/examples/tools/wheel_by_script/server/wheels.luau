--!strict

-- Base's Wheel tool, used from a script as if a player clicked: one
-- wheel on top of a frozen plate, its axle pointing up, and one on
-- the side of a frozen crate, its axle pointing out. Then each is
-- driven as if its forward key were held.
local player = Players.all()[1]
local plate = Entities.spawn("building_blocks:plate_1x1m", vector.create(-1, 0.6, -3), { frozen = true })
local crate = Entities.spawn("crates:crate_large", vector.create(1, 0.55, -3.3), { frozen = true })

local UP = vector.create(0, 1, 0)
local SIDE = vector.create(-1, 0, 0)
Tools.use(player, "tools:wheel", { { entity = plate, point = plate.position + UP * 0.025, normal = UP } })
Tools.use(player, "tools:wheel", { { entity = crate, point = crate.position + SIDE * 0.5, normal = SIDE } })

for _, thing in Entities.all() do
    if thing.kind == "tools:wheel" then
        thing:setValue("forwardHeld", true)
    end
end
