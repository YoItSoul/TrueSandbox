--!strict

-- Where players start in game modes that ask for spawn points:
-- Blue in the north-west, Red in the north-east, and a few free spots.
-- Every point is on ground that connects to the rest of the park, so
-- bots can walk from any of them to any other (the south-west pocket
-- and the south-east corner are closed off by the bowls).
local BLUE = { { -14, 4 }, { -14, 8 }, { -10, 12 }, { -14, 12 }, { -6, 8 } }
local RED = { { 14, 4 }, { 14, 8 }, { 10, 12 }, { 14, 12 }, { 12, -4 } }
local FREE = { { 0, 0 }, { -8, 8 }, { 4, -4 }, { 0, 12 } }

type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string? }

local points: { SpawnPoint } = {}
for _, spot in BLUE do
    table.insert(points, { x = spot[1], y = 1.2, z = spot[2], facing = 90, team = "Blue" })
end
for _, spot in RED do
    table.insert(points, { x = spot[1], y = 1.2, z = spot[2], facing = -90, team = "Red" })
end
for _, spot in FREE do
    table.insert(points, { x = spot[1], y = 1.2, z = spot[2], facing = 0 })
end
Messages.post("map:spawns", { points = points })

-- The open middle, for modes that fight over an area.
Messages.post("map:zones", { zones = {
    { name = "middle", x = 0, y = 1.5, z = 0, width = 5, height = 3, depth = 5 },
} })
