--!strict

local FirstView = require("./modules/first_view")

-- Where players start in game modes that ask for spawn points:
-- Blue along the south edge, Red along the north, both facing the
-- middle (facing 0 looks along -z), and a few free spots for
-- everyone-for-themselves (Sandbox uses these). The team rows stop
-- short of the pool in the south-east corner. The free spots are a
-- small square 6 to 9 meters south of the first pile
-- (server/layout.luau), each facing it. A spawn turns the player's
-- view the way the spot faces, so the first thing a new player sees
-- is something to knock over.
type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string? }

local FREE_SPOTS = { { -1.5, 0 }, { 1.5, 0 }, { -1.5, 3 }, { 1.5, 3 } }

local points: { SpawnPoint } = {}
for x = -12, 6, 4.5 do
    table.insert(points, { x = x, y = 1, z = 13, facing = 0, team = "Blue" })
    table.insert(points, { x = x, y = 1, z = -13, facing = 180, team = "Red" })
end
for _, spot in FREE_SPOTS do
    local x, z = spot[1], spot[2]
    table.insert(points, { x = x, y = 1, z = z, facing = FirstView.facingToward(x, z) })
end
Messages.post("map:spawns", { points = points })

-- The open middle, for modes that fight over an area.
Messages.post("map:zones", { zones = {
    { name = "middle", x = 0, y = 1.5, z = 0, width = 5, height = 3, depth = 5 },
} })
