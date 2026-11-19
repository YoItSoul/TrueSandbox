--!strict

-- The row of six small crates in Training Yard: the first stays as it is, and each of the
-- others gets one preset, in the colors it starts with.
local PRESETS: { MaterialPreset } = { "paint", "wind_foliage", "water", "glass", "emissive" }
local FIRST_CRATE = vector.create(3, 0.3, 3)
local CRATE_GAP = vector.create(0.8, 0, 0)

for index, preset in PRESETS do
    for _, crate in Entities.inRadius(FIRST_CRATE + CRATE_GAP * index, 0.3) do
        Materials.usePreset(crate, preset)
    end
end
