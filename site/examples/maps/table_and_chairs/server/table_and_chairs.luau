--!strict

-- Spawns every prop marker in the map: a table with four chairs around it.
for _, point in Maps.points("table_and_chairs") do
    if point.kind == "prop" then
        Entities.spawn(point.properties.model, point.position, { rotation = vector.create(0, point.facing, 0) })
    end
end
