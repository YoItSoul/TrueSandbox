--!strict

local Kinds = require("../../shared/drones")
local Drone = require("./drone")
local Hunting = require("./hunting")
local Turret = require("./turret")
local Whine = require("./whine")

-- ============================================================
-- The minigun
-- ============================================================
-- The barrels spin up when the drone has someone in sight, and it only
-- fires once they're turning fast enough and the turret (turret.luau)
-- points at the target. Rounds go where the barrels point. It fires in bursts with short
-- rests, every round with its own tracer, and it gets less accurate the
-- farther the target is and the worse the drone is flying. The barrels
-- keep turning for a moment after the last burst, then spin down.

local Minigun = {}

local FULL_SPIN = 18 -- barrel turns a second
local SPIN_UP_SECONDS = 1.0
local SPIN_DOWN_SECONDS = 2.5
local KEEP_SPINNING_SECONDS = 2.5
local ROUNDS_PER_SECOND = 14
local RANGE = 80
local SPREAD_DEGREES = 2.0
local ON_TARGET_DEGREES = 6 -- it only fires once the gun points about at the target
local LIMPING_SPREAD_DEGREES = 6.0
-- A tracer is a short streak somewhere along the round's path, not a
-- line all the way: drawn the whole way, 14 rounds a second read as
-- one solid laser.
local TRACER: BeamOptions = { style = "laser", width = 0.03, duration = 0.05, brightness = 2.5, color = Color.new(1, 0.78, 0.42) }
local TRACER_LENGTH = 3 -- meters

local function spinTo(drone: Drone.Drone, wanted: number, dt: number)
    local rate = FULL_SPIN / (if wanted > drone.gunSpin then SPIN_UP_SECONDS else SPIN_DOWN_SECONDS)
    local before = drone.gunSpin
    drone.gunSpin = math.clamp(wanted, before - rate * dt, before + rate * dt)
    Whine.update(drone, drone.gunSpin / FULL_SPIN)
    if math.abs(drone.gunSpin - before) > 0.01 or (wanted == 0 and before ~= 0) then
        if drone.gun.entity:isValid() then
            drone.gun.entity:setValue(Kinds.GUN_SPIN, drone.gunSpin, { visibleTo = "everyone" })
        end
    end
end

local function scattered(direction: vector, degrees: number): vector
    local spread = math.rad(degrees)
    local sideways = vector.normalize(vector.cross(direction, vector.create(0, 1, 0.001)))
    local upward = vector.cross(sideways, direction)
    local angle = math.random() * math.pi * 2
    local amount = math.random() * spread
    return vector.normalize(direction + sideways * math.cos(angle) * amount + upward * math.sin(angle) * amount)
end

local function hurt(hit: ServerRaycastHit, direction: vector, damage: number)
    local entity = hit.entity
    if not entity then
        return
    end
    local player = Players.fromEntity(entity)
    if player then
        player:damage(damage, { kind = "bullet", direction = direction })
        return
    end
    for _, character in Characters.all() do
        if character.entity.id == entity.id then
            character:damage(damage)
            return
        end
    end
    if not entity.frozen then
        entity:push(direction * 3)
    end
end

-- The muzzle flash and the puff where a round lands come from Base's
-- impacts mod, which a server may leave out.
local function playImpactEffect(name: string, at: vector, options: EffectOptions)
    if Mod.isLoaded("impacts") then
        Effects.play(`impacts:{name}`, at, options)
    end
end

-- One round, fired the way the barrels point: a trace from the muzzle,
-- and a tracer streak somewhere between it and wherever it stops.
-- A round sounds like what it hit, from the face's surface: wood,
-- metal, a player.
local function playImpactSound(hit: ServerRaycastHit)
    local sound = if hit.surface then Sounds.getSurfaceSounds(hit.surface).impact else nil
    if sound then
        Sounds.play(sound, { position = hit.point, volume = 0.5 })
    end
end

local function fireRound(drone: Drone.Drone, target: Person)
    local muzzle = Drone.muzzle(drone)
    local gun = drone.gun.entity
    local aim = vector.normalize(gun:toWorld(vector.create(0, 0, -1)) - gun.position)
    local isLimping = #drone.fans < #drone.kind.fans
    local spread = if isLimping then LIMPING_SPREAD_DEGREES else SPREAD_DEGREES
    local distance = vector.magnitude(Hunting.aimPoint(target) - muzzle)
    local direction = scattered(aim, spread + distance * 0.04)
    local hit = Physics.raycast(muzzle, direction, { range = RANGE, ignore = Drone.parts(drone) })
    local stop = if hit then hit.point else muzzle + direction * RANGE
    local length = vector.magnitude(stop - muzzle)
    local streak = math.min(TRACER_LENGTH, length)
    local from = muzzle + direction * (math.random() * (length - streak))
    Effects.beam(from, from + direction * streak, TRACER)
    playImpactEffect("muzzle_flash", muzzle, { scale = 0.8 })
    Sounds.play("drones:minigun_fire", { position = muzzle, pitch = 1.08, volume = 0.8, caption = "Drone gunfire" })
    if hit then
        playImpactEffect("bullet_impact", hit.point, { normal = hit.normal })
        playImpactSound(hit)
        hurt(hit, direction, drone.kind.gunDamage)
    end
end

-- Called every physics step.
function Minigun.step(drone: Drone.Drone, now: number, dt: number)
    local target = drone.target
    local inSight = target ~= nil and now - drone.lastSeenTime < 0.3
    local busy = inSight or now - drone.lastSeenTime < KEEP_SPINNING_SECONDS
    spinTo(drone, if busy then FULL_SPIN else 0, dt)
    local isOnTarget = Turret.error(drone, now) < ON_TARGET_DEGREES
    if not (target and inSight and isOnTarget) or drone.gunSpin < FULL_SPIN * 0.85 then
        return
    end
    if now > drone.restUntil and now > drone.burstUntil then
        drone.burstUntil = now + 1.2 + math.random() * 1.8
        drone.restUntil = drone.burstUntil + 0.8 + math.random() * 1.2
    end
    while now < drone.burstUntil and now >= drone.nextShot do
        fireRound(drone, target)
        drone.nextShot = math.max(drone.nextShot, now - 0.1) + 1 / ROUNDS_PER_SECOND
    end
end

return Minigun
