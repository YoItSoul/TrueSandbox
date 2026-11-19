--!strict

local Drone = require("./drone")
local Hunting = require("./hunting")

-- ============================================================
-- The gun turret
-- ============================================================
-- The minigun hangs from a mount under the drone and turns on it, a
-- little each way: it swings left and right and tilts up and down in
-- the drone's own frame, so it banks and pitches with the drone and
-- always stays on its mount. The drone turns to face its target and
-- the gun does the fine aiming, tracking them while they're in sight
-- and settling back to point ahead when they're not. It turns at a
-- limited speed, so a fast target can outrun it.

local Turret = {}

local TURN_SPEED = 160 -- degrees a second
local MOST_SIDEWAYS = 30 -- degrees left or right of straight ahead
local MOST_UP = 15
local MOST_DOWN = 40
local UP = vector.create(0, 1, 0)
local RIGHT = vector.create(1, 0, 0)

local function moveToward(from: number, to: number, most: number): number
    return from + math.clamp(to - from, -most, most)
end

-- Where the target is, as a swing and a tilt in the drone's own frame.
local function towardTarget(drone: Drone.Drone): (number, number)
    local target = drone.target :: Person
    local toward = Hunting.aimPoint(target) - drone.body:toWorld(drone.kind.gunOffset)
    local inDrone = drone.body:toLocalDirection(vector.normalize(toward))
    local level = vector.magnitude(vector.create(inDrone.x, 0, inDrone.z))
    return math.deg(math.atan2(-inDrone.x, -inDrone.z)), math.deg(math.atan2(inDrone.y, level))
end

local function canSeeTarget(drone: Drone.Drone, now: number): boolean
    return drone.target ~= nil and now - drone.lastSeenTime <= 1
end

-- Called every physics step, after the drone has moved.
function Turret.step(drone: Drone.Drone, now: number, dt: number)
    local swing, tilt = 0, 0
    if canSeeTarget(drone, now) then
        swing, tilt = towardTarget(drone)
    end
    local most = TURN_SPEED * dt
    drone.gun.yaw = moveToward(drone.gun.yaw, math.clamp(swing, -MOST_SIDEWAYS, MOST_SIDEWAYS), most)
    drone.gun.pitch = moveToward(drone.gun.pitch, math.clamp(tilt, -MOST_DOWN, MOST_UP), most)
    Turret.place(drone)
end

-- Puts the gun on its mount: turned like the drone, then swung and tilted.
function Turret.place(drone: Drone.Drone)
    local gun = drone.gun.entity
    if not gun:isValid() then
        return
    end
    gun.position = drone.body:toWorld(drone.kind.gunOffset)
    gun.rotation = drone.body.rotation
    gun:turn(drone.body:toWorldDirection(UP), drone.gun.yaw)
    gun:turn(gun:toWorldDirection(RIGHT), drone.gun.pitch)
end

-- How far off the target the gun points right now, in degrees. A target
-- outside the gun's reach is always too far off to shoot.
function Turret.error(drone: Drone.Drone, now: number): number
    if not canSeeTarget(drone, now) then
        return 180
    end
    local swing, tilt = towardTarget(drone)
    return math.max(math.abs(swing - drone.gun.yaw), math.abs(tilt - drone.gun.pitch))
end

return Turret
