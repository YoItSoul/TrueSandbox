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
-- The body's and each fan's health are values too, so a drone back
-- from a save is as hurt as it was.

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
    nextThink: number,
    fallingSince: number?,
}

local Drone = {}

local FAN_TURNS_PER_SECOND = 45
-- How close a part must be to where the body carries it to count as
-- the body's own, in meters.
local SAME_SPOT = 0.1

-- The body's tags, which come with its kind (server/drones.luau).
Drone.TAGS = { "npc", "drone", "drone_body", "military", "hostile" }

local function spawnFan(body: ServerEntity, layout: Kinds.FanLayout, health: number): Fan
    local fan = Entities.spawn(layout.model, body:toWorld(layout.offset), {
        rotation = body.rotation,
        frozen = true,
        tags = { "npc", "drone", "drone_fan", "military", "hostile" },
        values = { health = health },
    })
    fan:setValue(Kinds.FAN_SPIN, FAN_TURNS_PER_SECOND, { visibleTo = "everyone" })
    return { entity = fan, offset = layout.offset, health = health }
end

local function spawnGun(kind: Kinds.DroneKind, body: ServerEntity): ServerEntity
    return Entities.spawn(kind.gun, body:toWorld(kind.gunOffset), {
        rotation = body.rotation,
        frozen = true,
        tags = { "npc", "drone", "drone_gun", "military", "hostile" },
    })
end

local function makeDrone(kind: Kinds.DroneKind, body: ServerEntity, fans: { Fan }, gun: ServerEntity): Drone
    return {
        kind = kind,
        body = body,
        fans = fans,
        gun = { entity = gun, yaw = 0, pitch = 0 },
        health = body:getValue("health", kind.bodyHealth),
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
        nextThink = 0,
        fallingSince = if body:getValue("falling", false) then Timers.now() else nil,
    }
end

-- Builds a new drone around its body: lifts it off the ground and
-- puts its fans and gun on.
function Drone.build(kind: Kinds.DroneKind, body: ServerEntity): Drone
    body.position += vector.create(0, 2.5, 0)
    body:setValue("health", kind.bodyHealth)
    local fans: { Fan } = {}
    for _, layout in kind.fans do
        table.insert(fans, spawnFan(body, layout, kind.fanHealth))
    end
    return makeDrone(kind, body, fans, spawnGun(kind, body))
end

local function partAt(spot: vector, model: string, tag: string, isFree: (part: Entity) -> boolean): ServerEntity?
    for _, part in Entities.inRadius(spot, SAME_SPOT) do
        if part.model == model and part:hasTag(tag) and isFree(part) then
            return part
        end
    end
    return nil
end

-- A drone back from a save, or still in the world when this mod
-- reloads, finds the fans and gun it carried where it left them. A
-- fan shot off before stays off. isFree says a part isn't another
-- drone's.
function Drone.adopt(kind: Kinds.DroneKind, body: ServerEntity, isFree: (part: Entity) -> boolean): Drone
    local fans: { Fan } = {}
    for _, layout in kind.fans do
        local fan = partAt(body:toWorld(layout.offset), layout.model, "drone_fan", isFree)
        if fan then
            table.insert(fans, { entity = fan, offset = layout.offset, health = fan:getValue("health", kind.fanHealth) })
        end
    end
    local gun = partAt(body:toWorld(kind.gunOffset), kind.gun, "drone_gun", isFree) or spawnGun(kind, body)
    return makeDrone(kind, body, fans, gun)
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
