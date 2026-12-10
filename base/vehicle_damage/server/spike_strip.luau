--!strict

-- ============================================================
-- Spike strips
-- ============================================================
-- A spike strip lets down every whole tyre that rolls over it. The
-- tyre goes flat, and driven on, vehicle_damage.luau wears it down to
-- the rim. Each strip carries a touch zone a little taller than its
-- spikes. Every step, each vehicle in a strip's zone has its wheels
-- checked, and a wheel whose bottom is over the strip is let down.

local Strip = require("../shared/spike_strip")

local MODEL = `vehicle_damage:{Strip.MODEL}`
local HALF_LENGTH = 1.5 -- Meters, along the strip (its X).
local HALF_WIDTH = 0.11 -- Across it (its Z).
local TYRE_HALF_WIDTH = 0.1 -- A tyre touches the spikes from this far to either side.
local REACH = 0.25 -- How far above or below the strip a wheel's bottom can be.
-- The zone reaches up to a vehicle's body, since wheels aren't part of its shape.
local ZONE_SIZE = vector.create(HALF_LENGTH * 2 + 0.4, 2, HALF_WIDTH * 2 + 1)

local zones: { [number]: { strip: ServerEntity, zone: ServerZone } } = {}
-- Strips are looked at each tick only while there are any (below).
local followStrips: () -> ()

Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.model == MODEL then
        local zone = Zones.add({
            shape = "box",
            entity = entity,
            position = vector.create(0, 1, 0),
            size = ZONE_SIZE,
            kinds = { "entity" },
            touching = true,
        })
        zones[entity.id] = { strip = entity, zone = zone }
        followStrips()
    end
end)

Events.EntityRemoved:connect(function(entity)
    zones[entity.id] = nil
end)

local function isOverStrip(strip: ServerEntity, point: vector): boolean
    local at = strip:toLocal(point)
    return math.abs(at.x) <= HALF_LENGTH
        and math.abs(at.z) <= HALF_WIDTH + TYRE_HALF_WIDTH
        and math.abs(at.y) <= REACH
end

local function letDown(vehicle: ServerEntity, index: number, at: vector)
    vehicle:setWheelTyre(index, "flat")
    local sounds = Sounds.getSurfaceSounds("rubber")
    local sound = sounds.breaking or sounds.impactHeavy or sounds.impact
    if sound then
        Sounds.play(sound, { position = at, caption = "A tyre bursts" })
    end
end

local function spike(strip: ServerEntity, vehicle: ServerEntity)
    local down = vehicle:toWorldDirection(vector.create(0, -1, 0))
    for index, wheel in vehicle.wheels or {} do
        local bottom = vehicle:toWorld(wheel.position) + down * wheel.radius
        if wheel.tyre == "whole" and isOverStrip(strip, bottom) then
            letDown(vehicle, index, bottom)
        end
    end
end

local tickListener: Connection? = nil

local function everyTick()
    for _, placed in zones do
        for _, member in placed.zone:inside() do
            local vehicle = member :: ServerEntity
            if vehicle.isVehicle then
                spike(placed.strip, vehicle)
            end
        end
    end
    if next(zones) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followStrips()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

return {}
