--!strict

-- ============================================================
-- Traitor: where the map wants weapons and ammo
-- ============================================================
-- Map makers place "weapon_spot" and "ammo_spot" entities in
-- TrenchBroom (or empties with that "kind" in Blender). This module
-- finds them in every loaded map model, the entities tagged "map".
-- Maps built from scripts post "map:pickup_spots" instead:
--
--   Messages.post("map:pickup_spots", { spots = {
--       { x = 4, y = 0, z = 2, kind = "weapon", weapon = "primary" },
--       { x = 6, y = 0, z = 2, kind = "ammo", chance = 50 },
--   } })
--
-- A weapon spot's "weapon" is "any", "primary", "secondary", or one
-- weapon's name. "chance" (out of 100) is how often anything is there.

local Topics = require("./topics")

export type Spot = {
    position: vector,
    facing: number,
    weapon: string,
    chance: number,
}

export type Spots = {
    weapons: { Spot },
    ammo: { Spot },
}

local KINDS: { [string]: string } = { weapon_spot = "weapon", ammo_spot = "ammo" }

local posted: Spots = { weapons = {}, ammo = {} }

local function add(spots: Spots, kind: string, spot: Spot)
    table.insert(if kind == "weapon" then spots.weapons else spots.ammo, spot)
end

local function chanceOf(text: any): number
    local chance = tonumber(text)
    return if chance then math.clamp(chance, 0, 100) else 100
end

-- A spot of any other kind is skipped.
Messages.listen(Topics.MapPickupSpots, function(data: Topics.MapPickupSpots)
    posted = { weapons = {}, ammo = {} }
    for _, spot in data.spots do
        if spot.kind == "weapon" or spot.kind == "ammo" then
            add(posted, spot.kind, {
                position = vector.create(spot.x, spot.y, spot.z),
                facing = spot.facing or 0,
                weapon = spot.weapon or "any",
                chance = chanceOf(spot.chance),
            })
        end
    end
end)

local PickupSpots = {}

-- Every spot the loaded maps and scripts asked for.
function PickupSpots.all(): Spots
    local spots: Spots = { weapons = table.clone(posted.weapons), ammo = table.clone(posted.ammo) }
    local seen: { [string]: boolean } = {}
    for _, map in Entities.withTag("map") do
        local model = map.model
        if seen[model] then
            continue
        end
        seen[model] = true
        local ok, points = pcall(Maps.points, model)
        if not ok then
            continue
        end
        for _, point in points do
            local kind = KINDS[point.kind]
            if kind then
                local weapon = point.properties.weapon or ""
                add(spots, kind, {
                    position = map.position + point.position,
                    facing = point.facing,
                    weapon = if weapon ~= "" then weapon else "any",
                    chance = chanceOf(point.properties.chance),
                })
            end
        end
    end
    return spots
end

return PickupSpots
