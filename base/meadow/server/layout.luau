--!strict

-- The ground, frozen in place and tagged so tools leave it alone.
Entities.spawn("meadow", vector.create(0, 0, 0), { frozen = true, tags = { "map" } })

type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string? }

-- Four free spots in the flat middle, facing north toward the big bump,
-- and a team at each end.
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
