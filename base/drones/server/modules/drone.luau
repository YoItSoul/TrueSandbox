--!strict

local Kinds = require("../../shared/drones")

-- ============================================================
-- A drone and its parts
-- ============================================================
-- A drone is four objects: the body, two fans, and the minigun. The
-- fans and gun aren't joined to the body by physics; the drone carries
-- them along every frame, so each fan can still be hit and shot off on
-- its own, and the gun can turn on its mount to aim while the drone
-- flies however it likes. Each fan keeps its own health; the gun is
-- armored like the body, and hits on it count as hits on the body.

export type Fan = {
    entity: ServerEntity,
    offset: vector,
    health: number,
}

-- The gun: how far it's swung (yaw) and tilted (pitch) on its mount, in
-- degrees, in the drone's own frame.
export type Gun = {
    entity: ServerEntity,
    yaw: number,
    pitch: number,
}

export type Target = Person

export type Drone = {
    kind: Kinds.DroneKind,
    body: ServerEntity,
    fans: { Fan },
    gun: Gun,
    health: number,
    velocity: vector,
    yaw: number,
    pitch: number,
    home: vector,
    target: Target?,
    lastSeenAt: vector?,
    lastSeenTime: number,
    angryAt: Target?,
    angryUntil: number,
    gunSpin: number,
    nextShot: number,
    burstUntil: number,
    restUntil: number,
    plan: { [string]: any },
    fallingSince: number?,
}

local Drone = {}

local FAN_TURNS_PER_SECOND = 45
local TAGS = { "npc", "drone", "military", "hostile" }

local function spawnFan(body: ServerEntity, layout: Kinds.FanLayout, health: number): Fan
    local fan = Entities.spawn(layout.model, body:toWorld(layout.offset), {
        rotation = body.rotation,
        frozen = true,
        tags = { "npc", "drone", "drone_fan", "military", "hostile" },
    })
    fan:setValue(Kinds.FAN_SPIN, FAN_TURNS_PER_SECOND, { visibleTo = "everyone" })
    return { entity = fan, offset = layout.offset, health = health }
end

-- Builds a drone around a body that's already in the world.
function Drone.build(kind: Kinds.DroneKind, body: ServerEntity): Drone
    body.frozen = true
    for _, tag in TAGS do
        body:addTag(tag)
    end
    body:addTag("drone_body")
    body.position += vector.create(0, 2.5, 0)
    local fans: { Fan } = {}
    for _, layout in kind.fans do
        table.insert(fans, spawnFan(body, layout, kind.fanHealth))
    end
    local gun = Entities.spawn(kind.gun, body:toWorld(kind.gunOffset), {
        rotation = body.rotation,
        frozen = true,
        tags = { "npc", "drone", "drone_gun", "military", "hostile" },
    })
    return {
        kind = kind,
        body = body,
        fans = fans,
        gun = { entity = gun, yaw = 0, pitch = 0 },
        health = kind.bodyHealth,
        velocity = vector.zero,
        yaw = body.rotation.y,
        pitch = 0,
        home = body.position,
        lastSeenTime = -math.huge,
        angryUntil = 0,
        gunSpin = 0,
        nextShot = 0,
        burstUntil = 0,
        restUntil = 0,
        plan = {},
    }
end

-- The armor holds while every fan is still on.
function Drone.isArmored(drone: Drone): boolean
    return #drone.fans == #drone.kind.fans
end

-- Every object that belongs to the drone, for raycasts to look past.
function Drone.parts(drone: Drone): { Entity }
    local parts: { Entity } = { drone.body, drone.gun.entity }
    for _, fan in drone.fans do
        table.insert(parts, fan.entity)
    end
    return parts
end

-- Carries the fans along with the body.
function Drone.carryFans(drone: Drone)
    for _, fan in drone.fans do
        if fan.entity:isValid() then
            fan.entity.position = drone.body:toWorld(fan.offset)
            fan.entity.rotation = drone.body.rotation
        end
    end
end

-- The end of the barrels, wherever the gun points.
function Drone.muzzle(drone: Drone): vector
    local gun = drone.gun.entity
    if gun:isValid() then
        return gun:toWorld(drone.kind.muzzle)
    end
    return drone.body:toWorld(drone.kind.gunOffset)
end

return Drone
