--!strict

-- ============================================================
-- Route 9 Motel
-- ============================================================
-- Built from its blueprint (tools/proving_maps/specs/route9_motel.json)
-- by build_in_blender.py.
--
-- The walls, cover, and lights come in with the model. This script
-- places it, hangs the doors, and tells game modes where everyone
-- starts and which areas matter. Each spawn point belongs to one
-- set ("teams", "free_for_all", "hold", "pairs", "elimination",
-- "plant"), so each game mode can pick the set it wants.

local route9_motel = "route9_motel"

Entities.spawn(route9_motel, vector.create(0, 0, 0), { frozen = true, tags = { "map" } })

type SpawnPoint = { x: number, y: number, z: number, facing: number, team: string?, set: string? }
type Zone = {
    name: string,
    label: string?,
    order: number?,
    seconds: number?,
    x: number,
    y: number,
    z: number,
    width: number,
    height: number,
    depth: number,
}

local spawns: { SpawnPoint } = {}
local zones: { Zone } = {}
local barricades: { Zone } = {}

local function addSpawn(point: MapPoint)
    table.insert(spawns, {
        x = point.position.x,
        y = point.position.y,
        z = point.position.z,
        facing = point.facing,
        team = point.properties.team,
        set = point.properties.set,
    })
end

local function zoneOf(point: MapPoint): Zone
    return {
        name = point.properties.name or "zone",
        label = point.properties.label,
        order = tonumber(point.properties.order),
        seconds = tonumber(point.properties.seconds),
        x = point.position.x,
        y = point.position.y,
        z = point.position.z,
        width = point.size.x,
        height = point.size.y,
        depth = point.size.z,
    }
end

-- Breakable panes from the breakable_glass mod, when the game mode loads it.
local function glaze(point: MapPoint)
    pcall(function()
        Entities.spawn(point.properties.model, point.position, {
            rotation = vector.create(0, point.facing, 0),
            frozen = true,
            tags = { "glass" },
        })
    end)
end

local function hangRollupDoor(point: MapPoint)
    pcall(function()
        Entities.spawn("doors:rollup_door", point.position, {
            rotation = vector.create(0, point.facing, 0),
            frozen = true,
            tags = { "rollup_door" },
        })
    end)
end

local function hangDoor(point: MapPoint)
    pcall(function()
        Entities.spawn("doors:door", point.position, {
            rotation = vector.create(0, point.facing, 0),
            frozen = true,
            tags = { "door" },
        })
    end)
end

for _, point in Maps.points(route9_motel) do
    if point.kind == "info_player_start" or point.kind == "info_team_spawn" then
        addSpawn(point)
    elseif point.kind == "zone" then
        table.insert(zones, zoneOf(point))
    elseif point.kind == "barricade" then
        table.insert(barricades, zoneOf(point))
    elseif point.kind == "door" then
        hangDoor(point)
    elseif point.kind == "window" then
        glaze(point)
    elseif point.kind == "rollup_door" then
        hangRollupDoor(point)
    end
end

Messages.post("map:spawns", { points = spawns })
Messages.post("map:zones", { zones = zones })
-- It's night here: bots carry their weapon lights on (the weapon_light addon).
Messages.post("map:dark", {})
-- Lines a mode can close off, like keeping a team in its half of the map.
Messages.post("map:barricades", { barricades = barricades })
