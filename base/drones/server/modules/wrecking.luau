--!strict

local Kinds = require("../../shared/drones")
local Drone = require("./drone")
local Whine = require("./whine")

-- ============================================================
-- Damage and wrecks
-- ============================================================
-- Each part has its own health:
--
--   shoot a fan off   the fan blows, falls away, and takes the body's
--                     armor with it; the drone limps on one fan
--   shoot both off    the body drops out of the sky and blows up when
--                     it lands
--   wreck the body    it blows up and both fans go with it; while both
--                     fans are on, its armor stops 3/4 of the damage.
--                     The gun is armored like the body: hits on it
--                     count as hits on the body

local Wrecking = {}

local DEBRIS_SECONDS = 8
local MOST_FALLING_SECONDS = 6

local function blowFan(drone: Drone.Drone, index: number, falls: boolean)
    local fan = table.remove(drone.fans, index) :: Drone.Fan
    local entity = fan.entity
    if not entity:isValid() then
        return
    end
    Damage.explode({ preset = "frag", effect = "explosion_frag_air", position = entity.position, radius = 2.5, damage = 15, push = 4 })
    entity:setValue(Kinds.FAN_SPIN, 4, { visibleTo = "everyone" })
    if not falls then
        entity:destroy()
        return
    end
    entity:removeTag("drone_fan")
    entity:addTag("debris")
    entity.frozen = false
    entity:push(vector.create(math.random() * 4 - 2, 3, math.random() * 4 - 2))
    Timers.after(DEBRIS_SECONDS, function()
        if entity:isValid() then
            entity:destroy()
        end
    end)
end

-- The body blows up, and every fan with it.
function Wrecking.explode(drone: Drone.Drone)
    Whine.stop(drone)
    while #drone.fans > 0 do
        blowFan(drone, 1, false)
    end
    if drone.gun.entity:isValid() then
        drone.gun.entity:destroy()
    end
    if drone.body:isValid() then
        local effect = if drone.fallingSince then "explosion_rocket" else "explosion_rocket_air"
        Damage.explode({ preset = "rocket", effect = effect, position = drone.body.position, radius = 5, damage = 70, push = 8 })
        drone.body:destroy()
    end
end

-- Both fans are gone: the body falls, tumbling.
local function startFalling(drone: Drone.Drone, now: number)
    drone.fallingSince = now
    drone.body:setValue("falling", true)
    Whine.stop(drone)
    if drone.gun.entity:isValid() then
        drone.gun.entity:setValue(Kinds.GUN_SPIN, 0, { visibleTo = "everyone" })
    end
    drone.body.frozen = false
    drone.body.velocity = drone.velocity + vector.create(0, 1, 0)
end

-- A falling body blows up once it lands, or after a few seconds anyway.
function Wrecking.hasLanded(drone: Drone.Drone, now: number): boolean
    local since = drone.fallingSince
    if not since then
        return false
    end
    local settled = now - since > 0.6 and drone.body.velocity.y > -0.5
    return settled or now - since > MOST_FALLING_SECONDS
end

local function fanIndexOf(drone: Drone.Drone, entity: ServerEntity): number?
    for index, fan in drone.fans do
        if fan.entity.id == entity.id then
            return index
        end
    end
    return nil
end

local function hitFan(drone: Drone.Drone, entity: ServerEntity, damage: number, now: number)
    local index = fanIndexOf(drone, entity)
    if not index then
        return
    end
    local fan = drone.fans[index]
    fan.health -= damage
    fan.entity:setValue("health", fan.health)
    if fan.health > 0 then
        return
    end
    blowFan(drone, index, true)
    if #drone.fans == 0 then
        startFalling(drone, now)
    end
end

-- A hit on any part of the drone. Gives back true when the drone is
-- done for and should be forgotten.
function Wrecking.hit(drone: Drone.Drone, entity: ServerEntity, damage: number, now: number): boolean
    if drone.fallingSince then
        return false
    end
    if entity.id ~= drone.body.id and entity.id ~= drone.gun.entity.id then
        hitFan(drone, entity, damage, now)
        return false
    end
    local taken = if Drone.isArmored(drone) then damage * (1 - drone.kind.armor) else damage
    drone.health -= taken
    drone.body:setValue("health", drone.health)
    if drone.health <= 0 then
        Wrecking.explode(drone)
        return true
    end
    return false
end

return Wrecking
