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
-- Each kind of drone is a kind of entity (Entities.define), and the
-- game hands us each body (onSpawned). A new one, from the spawn menu
-- or Entities.spawn("drones:circler", position), is built into a
-- whole drone. One back from a save, or still in the world when this
-- mod reloads, takes back the fans and gun it was carrying. Every
-- part (body, fans, and gun) points back to its drone, so a hit on any
-- part finds it.

local drones: { [number]: Drone.Drone } = {}
local partOf: { [number]: Drone.Drone } = {}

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

local function isFree(part: Entity): boolean
    return partOf[part.id] == nil
end

-- A body with health has been built before.
local function takeOver(kind: Kinds.DroneKind, body: ServerEntity)
    if drones[body.id] then
        return
    end
    local isNew = body:getValue("health") == nil
    remember(if isNew then Drone.build(kind, body) else Drone.adopt(kind, body, isFree))
end

-- ============================================================
-- Every physics step
-- ============================================================
-- Drones go by the game's clock, Timers.now(), so they fly, aim, and
-- fire the same at any frame rate. Each one thinks about whom to hunt
-- four times a second, and flies every step.

local THINK_EVERY = 0.25

local function step(body: ServerEntity, deltaSeconds: number)
    local drone = drones[body.id]
    if not drone then
        return
    end
    local now = Timers.now()
    if drone.fallingSince then
        Turret.place(drone)
        if Wrecking.hasLanded(drone, now) then
            Wrecking.explode(drone)
            forget(drone)
        end
        return
    end
    if now >= drone.nextThink then
        drone.nextThink = now + THINK_EVERY
        Hunting.update(drone, now)
    end
    Flight.step(drone, now, deltaSeconds)
    Turret.step(drone, now, deltaSeconds)
    Minigun.step(drone, now, deltaSeconds)
    Missiles.step(drone, now)
end

-- ============================================================
-- Getting hit
-- ============================================================

-- The one thing about drones a player can't guess: the body shrugs
-- off most of a hit while both fans spin. The first time a player
-- hits that armor, a toast says so, once a game.
local toldAboutFans: { [string]: boolean } = {}

local function tellAboutFans(drone: Drone.Drone, part: ServerEntity, attacker: any)
    local isArmorHit = part.id == drone.body.id or part.id == drone.gun.entity.id
    if not attacker or typeof(attacker) == "Character" or not isArmorHit or not Drone.isArmored(drone) then
        return
    end
    if not toldAboutFans[attacker.matchId] then
        toldAboutFans[attacker.matchId] = true
        Toasts.show("Its armor holds while both fans spin. Shoot the fans.", { to = attacker })
    end
end

local function takeHit(drone: Drone.Drone, part: ServerEntity, hit: EntityHit)
    tellAboutFans(drone, part, hit.attacker)
    local now = Timers.now()
    Hunting.provoke(drone, hit.attacker, now)
    drone.plan.shot = true
    if Wrecking.hit(drone, part, hit.damage, now) then
        forget(drone)
    end
end

-- A body removed some other way (undo, cleanup) takes its parts with it.
local function takeApart(body: Entity)
    local drone = drones[body.id]
    if not drone then
        return
    end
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

-- ============================================================
-- The kinds
-- ============================================================

for _, kind in Kinds.KINDS do
    if Kinds.isBuildable(kind) then
        Entities.define(kind.id, {
            model = kind.body,
            frozen = true,
            tags = Drone.TAGS,
            onSpawned = function(body)
                takeOver(kind, body)
            end,
            onStep = step,
            onHit = function(body, hit)
                local drone = drones[body.id]
                if drone then
                    takeHit(drone, body, hit)
                end
            end,
            onRemoved = takeApart,
        })
    end
end
Kinds.listInSpawnMenu()

-- The fans and the gun aren't kinds of their own: a hit on one goes to
-- its drone, and one removed some other way is let go of.
Events.EntityHit:connect(function(hit)
    local drone = partOf[hit.entity.id]
    if drone and hit.entity.id ~= drone.body.id then
        takeHit(drone, hit.entity, hit)
    end
end)

Events.EntityRemoved:connect(function(entity)
    local drone = partOf[entity.id]
    if drone and entity.id ~= drone.body.id then
        partOf[entity.id] = nil
    end
end)
