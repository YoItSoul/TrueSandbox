--!strict

local Drone = require("./drone")

-- ============================================================
-- Missiles
-- ============================================================
-- Drones with missile pods (the Raptor) fire a salvo when they spot
-- someone. The missiles kick out sideways and down from both wings,
-- burning bright, so the salvo opens like a pair of angel wings. Then
-- each one turns and flies to where the target was standing when the
-- drone fired. They don't follow anyone: keep moving and they miss.
-- Each one bursts like a grenade where it lands.

local Missiles = {}

local SPEED = 60 -- meters a second at full burn
local PER_SIDE = 3
local BETWEEN_SHOTS = 0.09
local SALVO_EVERY = 7
local EJECT_SIDEWAYS = { 9, 14 }
local EJECT_DOWN = { 1, 4 }
local BURN_AFTER = { 0.45, 0.7 } -- seconds of falling before each motor lights
local TURN_RATE = 260 -- degrees a second
local ACCELERATION = 150
local LIFETIME = 6
local MODEL = "drones:missile"
local TRAIL = "drones:missile_trail"
local SEEN_RECENTLY = 0.5
local LOCK_SECONDS = 2.5 -- how long it must have its target in sight before a salvo
local SCATTER = { 1.5, 5 } -- meters from where it saw its target that each missile aims
-- Six full frag blasts kill anyone near, so each missile bursts smaller.
local BLAST = { preset = "frag" :: "frag", radius = 5, damage = 45, push = 14 }

-- When each drone may fire again, kept here (not in drone.plan, which
-- the flight module replaces as it changes plans).
local nextSalvo: { [Drone.Drone]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Since when each drone has had its target in sight without a break.
local lockedSince: { [Drone.Drone]: number } = setmetatable({}, { __mode = "k" }) :: any

local function between(range: { number }): number
    return range[1] + math.random() * (range[2] - range[1])
end

local function burst(position: vector)
    Damage.explode({ preset = BLAST.preset, radius = BLAST.radius, damage = BLAST.damage, push = BLAST.push, position = position })
end

-- Where one missile of a salvo aims: a spot of its own round where the
-- target was seen, each a sixth of the way round from the last, so the
-- salvo lands in a ring instead of all on one spot.
local function aimFor(seenAt: vector, index: number, count: number): vector
    local angle = (index / count + math.random() * 0.1) * math.pi * 2
    local distance = between(SCATTER)
    return seenAt + vector.create(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

local function launch(drone: Drone.Drone, pod: vector, side: number, aimAt: vector)
    if not drone.body:isValid() then
        return
    end
    local sideways = drone.body:toWorld(vector.create(side, 0, 0)) - drone.body.position
    local velocity = sideways * between(EJECT_SIDEWAYS) + vector.create(0, -between(EJECT_DOWN), 0)
    Weapons.projectile({
        origin = drone.body:toWorld(pod),
        velocity = velocity,
        gravity = 1,
        model = MODEL,
        trail = TRAIL,
        target = aimAt,
        steerAfterSeconds = between(BURN_AFTER),
        turnSpeed = TURN_RATE,
        acceleration = ACCELERATION,
        maxSpeed = SPEED,
        lifetime = LIFETIME,
        onHit = function(missile, _hit)
            burst(missile.position)
            missile:destroy()
        end,
        onExpire = function(missile)
            burst(missile.position)
        end,
    })
end

-- Called every physics step.
function Missiles.step(drone: Drone.Drone, now: number)
    local pods = drone.kind.missilePods
    local seenAt = drone.lastSeenAt
    if not pods or not seenAt or now - drone.lastSeenTime > SEEN_RECENTLY then
        lockedSince[drone] = nil
        return
    end
    lockedSince[drone] = lockedSince[drone] or now
    if now < (nextSalvo[drone] or 0) or now - lockedSince[drone] < LOCK_SECONDS then
        return
    end
    nextSalvo[drone] = now + SALVO_EVERY + math.random() * 2
    for shot = 0, PER_SIDE - 1 do
        for index, pod in pods do
            local side = if index % 2 == 1 then -1 else 1
            local delay = (shot * #pods + index - 1) * BETWEEN_SHOTS
            local aimAt = aimFor(seenAt, shot * #pods + index, PER_SIDE * #pods)
            Timers.after(delay, function()
                launch(drone, pod, side, aimAt)
            end)
        end
    end
end

return Missiles
