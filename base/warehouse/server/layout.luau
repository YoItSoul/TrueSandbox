--!strict

-- ============================================================
-- The Warehouse
-- ============================================================
-- A map made in TrenchBroom (assets/maps/warehouse.map). The walls,
-- floors, and lamps come in with the model, and Base puts in the
-- props (the map_props addon). This script turns the other things
-- the mapper placed into the game: spawn points, zones, and doors.
-- Copy it for your own TrenchBroom map and change the model name.

local MODEL = "warehouse"

Entities.spawn(MODEL, vector.create(0, 0, 0), { frozen = true, tags = { "map" } })

-- ============================================================
-- 1. Spawn points, for game modes that ask for them
-- ============================================================

type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string? }
type Zone = { name: string, x: number, y: number, z: number, width: number, height: number, depth: number }

local spawns: { SpawnPoint } = {}
local zones: { Zone } = {}

-- ============================================================
-- 2. Everything the mapper placed
-- ============================================================

for _, point in Maps.points(MODEL) do
    local turned = vector.create(0, point.facing, 0)
    if point.kind == "info_player_start" or point.kind == "info_team_spawn" then
        table.insert(spawns, {
            x = point.position.x,
            y = point.position.y,
            z = point.position.z,
            facing = point.facing,
            team = point.properties.team,
        })
    elseif point.kind == "zone" then
        -- Areas for game modes, like ground to hold in king of the hill.
        table.insert(zones, {
            name = point.properties.name or "zone",
            x = point.position.x,
            y = point.position.y,
            z = point.position.z,
            width = point.size.x,
            height = point.size.y,
            depth = point.size.z,
        })
    elseif point.kind == "door" then
        pcall(function()
            Entities.spawn("doors:door", point.position, {
                rotation = turned,
                frozen = true,
                tags = { "door" },
                values = { locked = point.properties.locked == "1" },
            })
        end)
    end
end

Messages.post("map:spawns", { points = spawns })
Messages.post("map:zones", { zones = zones })
