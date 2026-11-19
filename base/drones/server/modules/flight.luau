--!strict

local Drone = require("./drone")
local Hunting = require("./hunting")

-- ============================================================
-- Flight
-- ============================================================
-- Every physics step a drone picks a point it wants to be at, then
-- steers toward it: it speeds up and slows down smoothly, keeps off the
-- ground, slides along walls instead of flying through them, and tilts
-- the way it's going. Each style of hunting picks its point its own way:
--
--   circle  orbits its target at a middle distance, swapping direction now and then
--   stalk   hovers far off at a perch, then moves to a new one when shot or blinded
--   dive    climbs high, then dives at its target in a strafing run and pulls up past it
--
-- With one fan left a drone can't hold steady: it limps along slower,
-- sinking, spinning, and tipped toward its missing fan.

local Flight = {}

local STEERING = 1.6 -- how quickly it reaches the speed it wants
local CRUISE_HEIGHT = 6
local LOWEST_CLEARANCE = 2.5
local WALL_LOOKAHEAD = 2.0
local PATROL_RADIUS = 18

local function aroundTarget(drone: Drone.Drone, target: Person, distance: number, height: number, angle: number): vector
    local at = Hunting.entityOf(target).position
    return at + vector.create(math.cos(angle) * distance, height, math.sin(angle) * distance)
end

local function bearingFrom(target: Person, drone: Drone.Drone): number
    local away = drone.body.position - Hunting.entityOf(target).position
    return math.atan2(away.z, away.x)
end

local function circlePoint(drone: Drone.Drone, target: Person, now: number, dt: number): vector
    local plan = drone.plan
    if not plan.angle then
        plan.angle = bearingFrom(target, drone)
        plan.turn = if math.random() < 0.5 then 0.35 else -0.35
        plan.swapAt = now + math.random(6, 10)
    end
    if now > plan.swapAt then
        plan.turn = -plan.turn
        plan.swapAt = now + math.random(6, 10)
    end
    plan.angle += plan.turn * dt
    return aroundTarget(drone, target, 14, 5, plan.angle)
end

local function stalkPoint(drone: Drone.Drone, target: Person, now: number): vector
    local plan = drone.plan
    local blinded = now - drone.lastSeenTime > 3
    if not plan.perch or now > plan.moveAt or blinded or plan.shot then
        plan.perch = bearingFrom(target, drone) + (math.random() - 0.5) * 2.2
        plan.moveAt = now + math.random(8, 12)
        plan.shot = false
    end
    return aroundTarget(drone, target, 26, 3, plan.perch)
end

local function divePoint(drone: Drone.Drone, target: Person): vector
    local plan = drone.plan
    local at = Hunting.entityOf(target).position
    local flat = vector.create(drone.body.position.x - at.x, 0, drone.body.position.z - at.z)
    local distance = vector.magnitude(flat)
    if plan.phase == nil or plan.phase == "climb" then
        plan.phase = if distance > 28 and drone.body.position.y > at.y + 11 then "dive" else "climb"
        plan.angle = plan.angle or bearingFrom(target, drone)
        return aroundTarget(drone, target, 32, 14, plan.angle)
    elseif plan.phase == "dive" then
        if distance < 6 then
            plan.phase = "pull"
            plan.exit = at - flat / math.max(distance, 0.1) * 26 + vector.create(0, 9, 0)
        end
        return at + vector.create(0, 1.5, 0)
    end
    if vector.magnitude(drone.body.position - plan.exit) < 4 then
        plan.phase = "climb"
        plan.angle = bearingFrom(target, drone)
    end
    return plan.exit
end

local function patrolPoint(drone: Drone.Drone, now: number): vector
    local angle = now * 0.15 + drone.body.id
    local search = drone.lastSeenAt or drone.home
    return search + vector.create(math.cos(angle) * PATROL_RADIUS, CRUISE_HEIGHT, math.sin(angle) * PATROL_RADIUS)
end

-- Where the drone wants to be right now.
function Flight.goal(drone: Drone.Drone, now: number, dt: number): vector
    local target = drone.target
    if not target then
        drone.plan = {}
        return patrolPoint(drone, now)
    end
    local style = drone.kind.style
    if style == "circle" then
        return circlePoint(drone, target, now, dt)
    elseif style == "stalk" then
        return stalkPoint(drone, target, now)
    end
    return divePoint(drone, target)
end

-- Keeps the drone at least LOWEST_CLEARANCE above whatever is under it.
local function keepOffGround(drone: Drone.Drone, goal: vector): vector
    local below = Physics.raycast(drone.body.position, vector.create(0, -1, 0), { range = 40, ignore = Drone.parts(drone) })
    local floor = if below then below.point.y else drone.body.position.y - 40
    return vector.create(goal.x, math.max(goal.y, floor + LOWEST_CLEARANCE), goal.z)
end

-- Takes out the part of the velocity that would fly into a wall.
local function slideAlongWalls(drone: Drone.Drone, velocity: vector): vector
    local speed = vector.magnitude(velocity)
    if speed < 0.01 then
        return velocity
    end
    local hit = Physics.raycast(drone.body.position, velocity / speed, { range = WALL_LOOKAHEAD + speed * 0.2, ignore = Drone.parts(drone) })
    if not hit then
        return velocity
    end
    local into = vector.dot(velocity, hit.normal)
    return if into < 0 then velocity - hit.normal * into + vector.create(0, 1.5, 0) else velocity
end

local function turnToward(from: number, to: number, most: number): number
    local difference = (to - from + 540) % 360 - 180
    return from + math.clamp(difference, -most, most)
end

-- The way the drone faces: its target, so the gun (which only swings a
-- little on its mount) can reach them, or else the way it's going.
local function wantedYaw(drone: Drone.Drone): number
    local target = drone.target
    local toward = if target then Hunting.entityOf(target).position - drone.body.position else drone.velocity
    if vector.magnitude(vector.create(toward.x, 0, toward.z)) < 0.1 then
        return drone.yaw
    end
    return math.deg(math.atan2(-toward.x, -toward.z))
end

-- While its target is in sight, the drone leans a little toward them
-- (the gun turret does the real aiming); otherwise it only tips with its
-- speed, like any drone.
local function wantedPitch(drone: Drone.Drone, now: number, tilt: number): number
    local target = drone.target
    if not target or now - drone.lastSeenTime > 1 then
        return tilt
    end
    local toward = Hunting.aimPoint(target) - Drone.muzzle(drone)
    local level = vector.magnitude(vector.create(toward.x, 0, toward.z))
    return math.clamp(math.deg(math.atan2(toward.y, level)) * 0.35 + tilt * 0.6, -25, 20)
end

-- With one fan the drone limps: slower, sinking, spinning toward the missing side.
local function limp(drone: Drone.Drone, goal: vector, now: number): (vector, number)
    local wobble = vector.create(math.sin(now * 2.3) * 3, -1.5, math.cos(now * 1.9) * 3)
    return goal + wobble, drone.kind.speed * 0.45
end

-- Moves the drone one physics step toward where it wants to be.
function Flight.step(drone: Drone.Drone, now: number, dt: number)
    local goal = Flight.goal(drone, now, dt)
    local speed = drone.kind.speed
    local isLimping = #drone.fans < #drone.kind.fans
    if isLimping then
        goal, speed = limp(drone, goal, now)
    end
    goal = keepOffGround(drone, goal)
    local toward = goal - drone.body.position
    local distance = vector.magnitude(toward)
    local wanted = if distance > 0.05 then toward / distance * math.min(speed, distance * 1.2) else vector.zero
    local previous = drone.velocity
    drone.velocity = slideAlongWalls(drone, vector.lerp(previous, wanted, math.min(1, STEERING * dt)))
    drone.body.position += drone.velocity * dt + vector.create(0, math.sin(now * 1.7 + drone.body.id) * 0.12 * dt, 0)
    local spin = if isLimping then 140 * dt else 0
    drone.yaw = turnToward(drone.yaw + spin, wantedYaw(drone) + spin, 150 * dt)
    local yaw = math.rad(drone.yaw)
    local forward = vector.create(-math.sin(yaw), 0, -math.cos(yaw))
    local right = vector.create(math.cos(yaw), 0, -math.sin(yaw))
    local tilt = math.clamp(-vector.dot(drone.velocity, forward) * 1.6, -30, 30)
    drone.pitch = turnToward(drone.pitch, wantedPitch(drone, now, tilt), 90 * dt)
    local roll = -vector.dot(drone.velocity, right) * 1.6 + (if isLimping then 25 else 0)
    drone.body.rotation = vector.create(drone.pitch, drone.yaw, math.clamp(roll, -35, 35))
    Drone.carryFans(drone)
end

return Flight
