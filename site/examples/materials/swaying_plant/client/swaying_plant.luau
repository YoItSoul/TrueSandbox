--!strict

-- The potted plant in Training Yard sways in the wind, in one flat green.
for _, plant in Entities.inRadius(vector.create(2, 0.2, 9), 0.5) do
    Materials.usePreset(plant, "wind_foliage")
    Materials.setParameter(plant, "windStrength", 0.4)
end
