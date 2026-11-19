--!strict

local CATEGORY = "Building"

local ITEMS = {
    { name = "Cube 25 cm", model = "cube_25cm" },
    { name = "Cube 50 cm", model = "cube_50cm" },
    { name = "Cube 75 cm", model = "cube_75cm" },
    { name = "Cube 1 m", model = "cube_1m" },
    { name = "Cube 2 m", model = "cube_2m" },
    { name = "Cube 3 m", model = "cube_3m" },
    { name = "Plate 1 x 1 m", model = "plate_1x1m" },
    { name = "Plate 1 x 2 m", model = "plate_1x2m" },
    { name = "Plate 2 x 2 m", model = "plate_2x2m" },
    { name = "Plate 2 x 4 m", model = "plate_2x4m" },
    { name = "Plate 4 x 4 m", model = "plate_4x4m" },
    { name = "Beam 1 m", model = "beam_1m" },
    { name = "Beam 2 m", model = "beam_2m" },
    { name = "Beam 4 m", model = "beam_4m" },
    { name = "Wall 2 x 3 m", model = "wall_2x3m" },
    { name = "Wall 4 x 3 m", model = "wall_4x3m" },
    { name = "Ramp 1 m", model = "ramp_1m" },
    { name = "Ramp 2 x 1 m", model = "ramp_2x1m" },
}

for _, item in ITEMS do
    Spawnlist.add({ id = item.model, category = CATEGORY, name = item.name, spawns = item.model })
end

return table.freeze(ITEMS)
