--!strict

local FOLIAGE_TAG = "foliage"
local WIND_PRESET: MaterialPreset = "wind_foliage"
local WIND_STRENGTH_PARAMETER = "windStrength"
local WIND_STRENGTH = 0.4
local LOOK: LookProfile = "bodycam"

local function addWind(entity: Entity)
    if entity:hasTag(FOLIAGE_TAG) then
        Materials.usePreset(entity, WIND_PRESET)
        Materials.setParameter(entity, WIND_STRENGTH_PARAMETER, WIND_STRENGTH)
    end
end

Looks.apply(LOOK)

for _, plant in Entities.withTag(FOLIAGE_TAG) do
    addWind(plant)
end

Events.EntityStreamedIn:connect(addWind)
