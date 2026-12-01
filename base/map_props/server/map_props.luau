--!strict

-- ============================================================
-- Map props: the props and water a mapper placed
-- ============================================================
-- A TrenchBroom map places props from any mod with `prop`
-- markers ("true:oil_drum", "crates:crate_small"), pools with
-- `water` brushes, and ladders with `ladder` brushes (a Hammer
-- map's func_ladder). This puts them in on every map, turned
-- and moved with the map, so a map's own script doesn't have
-- to. Water and ladders go again when their map does. A game mode that
-- wants its maps bare can leave this addon out with `excludes`.
-- ============================================================

local done: { [number]: boolean } = {}
local watersOf: { [number]: { Water } } = {}

-- Turns a spot around the up axis, the way the game turns things.
local function turned(spot: vector, degrees: number): vector
    local angle = math.rad(degrees)
    local cos, sin = math.cos(angle), math.sin(angle)
    return vector.create(spot.x * cos + spot.z * sin, spot.y, -spot.x * sin + spot.z * cos)
end

local function placeProps(map: ServerEntity)
    if done[map.id] then
        return
    end
    done[map.id] = true
    local found, points = pcall(Maps.points, map.model)
    if not found then
        return
    end
    local turn = map.rotation.y
    -- Water is a box that can't be turned, so a map turned a quarter
    -- of the way round swaps its width and length.
    local isSideways = math.abs(math.sin(math.rad(turn))) > 0.7
    watersOf[map.id] = {}
    for _, point in points do
        local model = point.properties.model
        if point.kind == "water" then
            local size = point.size
            table.insert(watersOf[map.id], Physics.addWater({
                position = map.position + turned(point.position, turn),
                size = if isSideways then vector.create(size.z, size.y, size.x) else size,
                density = tonumber(point.properties.density) or 1000,
            }))
        elseif point.kind == "ladder" then
            -- The map carries it, so it turns and moves with the map
            -- and goes with it.
            Zones.add({
                ladder = true,
                entity = map,
                position = point.position,
                rotation = vector.create(0, point.facing, 0),
                size = point.size,
            })
        elseif point.kind == "prop" and model then
            -- A prop from a mod this game didn't load is left out.
            pcall(function()
                Entities.spawn(model, map.position + turned(point.position, turn), {
                    rotation = vector.create(0, point.facing + turn, 0),
                    frozen = point.properties.frozen == "1",
                })
            end)
        end
    end
end

-- Another mod may have destroyed the map the moment it spawned.
Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity:hasTag("map") then
        placeProps(entity)
    end
end)

Events.EntityRemoved:connect(function(entity)
    for _, water in watersOf[entity.id] or {} do
        if water:isValid() then
            water:destroy()
        end
    end
    watersOf[entity.id] = nil
    done[entity.id] = nil
end)

for _, entity in Entities.withTag("map") do
    placeProps(entity)
end
