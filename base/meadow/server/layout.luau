--!strict

-- The ground and the concrete pad in its middle, frozen in place and
-- tagged so tools leave them alone.
local MAP = table.freeze({ frozen = true, tags = { "map" } } :: EntitySpawnOptions)
Entities.spawn("meadow", vector.create(0, 0, 0), MAP)
Entities.spawn("spawn_pad", vector.create(0, 0, 0), MAP)

type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string? }

-- Four free spots on the pad, facing north toward the big bump, and a
-- team at each end of the flat middle.
local points: { SpawnPoint } = {
    { x = -1.5, y = 1, z = -1.5, facing = 180 },
    { x = 1.5, y = 1, z = -1.5, facing = 180 },
    { x = -1.5, y = 1, z = 1.5, facing = 180 },
    { x = 1.5, y = 1, z = 1.5, facing = 180 },
}
for step = -2, 2 do
    table.insert(points, { x = step * 2, y = 1, z = -9, facing = 0, team = "Blue" })
    table.insert(points, { x = step * 2, y = 1, z = 9, facing = 180, team = "Red" })
end

Messages.post("map:spawns", { points = points })
Messages.post("map:zones", { zones = {
    { name = "middle", x = 0, y = 1.5, z = 0, width = 12, height = 3, depth = 12 },
} })
