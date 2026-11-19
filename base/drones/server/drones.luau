--!strict

local Kinds = require("../shared/drones")
local Drone = require("./modules/drone")
local Flight = require("./modules/flight")
local Hunting = require("./modules/hunting")
local Minigun = require("./modules/minigun")
local Missiles = require("./modules/missiles")
local Turret = require("./modules/turret")
local Wrecking = require("./modules/wrecking")

-- ============================================================
-- Keeping track of drones
-- ============================================================
-- Spawning a drone from the spawn menu puts its body in the world;
-- this turns that body into a whole drone. Every part (body and fans)
-- points back to its drone, so a hit on any part finds it.

local drones: { [number]: Drone.Drone } = {}
local partOf: { [number]: Drone.Drone } = {}
local picked: { [string]: Kinds.DroneKind } = {}

local function remember(drone: Drone.Drone)
    drones[drone.body.id] = drone
    for _, part in Drone.parts(drone) do
        partOf[part.id] = drone
    end
end

local function forget(drone: Drone.Drone)
    drones[drone.body.id] = nil
    for id, owner in partOf do
        if owner == drone then
            partOf[id] = nil
        end
    end
end

local function kindForBody(entity: ServerEntity): Kinds.DroneKind?
    local owner = entity.owner
    local choice = if owner then picked[owner.matchId] else nil
    if choice and choice.body == entity.model then
        picked[(owner :: ServerPlayer).matchId] = nil
        return choice
    end
    for _, kind in Kinds.KINDS do
        if kind.body == entity.model then
            return kind
        end
    end
    return nil
end

-- The spawn menu spawns the body; remember which kind the player picked.
Events.SpawnRequested:connect(function(request)
    local kind = Kinds.spawnItems[request.item.id]
    if kind then
        picked[request.player.matchId] = kind
    end
end)

-- Whatever spawned the body has had its say by now (its owner, tags,
-- and values), since the game passes EntitySpawned on a moment later.
-- Another mod may have destroyed it already, though.
Events.EntitySpawned:connect(function(entity)
    if not entity:isValid() or drones[entity.id] or entity:hasTag("drone") then
        return
    end
    local kind = kindForBody(entity)
    if kind then
        remember(Drone.build(kind, entity))
    end
end)

-- ============================================================
-- Every physics step
-- ============================================================
-- Drones go by the game's clock, Timers.now(), so they fly, aim, and
-- fire the same at any frame rate.

local THINK_EVERY = 0.25
local nextThink = 0

Events.FixedUpdate:connect(function(dt)
    local now = Timers.now()
    local think = now >= nextThink
    if think then
        nextThink = now + THINK_EVERY
    end
    for _, drone in drones do
        if not drone.body:isValid() then
            forget(drone)
        elseif drone.fallingSince then
            Turret.place(drone)
            if Wrecking.hasLanded(drone, now) then
                Wrecking.explode(drone)
                forget(drone)
            end
        else
            if think then
                Hunting.update(drone, now)
            end
            Flight.step(drone, now, dt)
            Turret.step(drone, now, dt)
            Minigun.step(drone, now, dt)
            Missiles.step(drone, now)
        end
    end
end)

-- ============================================================
-- Getting hit
-- ============================================================

Events.EntityHit:connect(function(hit)
    local drone = partOf[hit.entity.id]
    if not drone then
        return
    end
    local now = Timers.now()
    Hunting.provoke(drone, hit.attacker, now)
    drone.plan.shot = true
    if Wrecking.hit(drone, hit.entity, hit.damage, now) then
        forget(drone)
    end
end)

-- A part removed some other way (undo, cleanup) takes the drone apart.
Events.EntityRemoved:connect(function(entity)
    local drone = partOf[entity.id]
    if not drone then
        return
    end
    partOf[entity.id] = nil
    if entity.id == drone.body.id then
        for _, fan in drone.fans do
            if fan.entity:isValid() then
                fan.entity:destroy()
            end
        end
        if drone.gun.entity:isValid() then
            drone.gun.entity:destroy()
        end
        forget(drone)
    end
end)
