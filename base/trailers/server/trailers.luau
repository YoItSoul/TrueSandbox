--!strict

-- ============================================================
-- Trailers: hitching one vehicle behind another
-- ============================================================
-- Hitch and Unhitch are lines in the interaction menu (G) and the
-- context menu (C), on a vehicle. Hitch joins the vehicle you look at
-- to the nearest one whose back meets its front, or whose front meets
-- its back, so you can pick either the trailer or what tows it.
--
-- Where they meet:
--   - the tower's point "hitch" and the towed vehicle's point "tongue",
--     from points in models.toml; Base's trailer has a tongue;
--   - without them, a spot just behind the back wheels, or just in
--     front of the front wheels, so any vehicle can tow another.
--
-- The towed one is moved the last few centimeters so the two meet,
-- and joined there with a ball joint: it swings and tips on the hitch,
-- up to a jackknife, but no further. The two don't bump into each
-- other. A towed vehicle more than three times heavier than its tower
-- isn't hitched: a light vehicle can't hold it, and the joint would
-- throw it around. A hard crash snaps the hitch, like any joint.
--
-- Any ball joint between two vehicles counts as a hitch, so one made
-- with the tool gun's Ball joint unhitches here too. Joints come back
-- with a saved situation or a duplicated build, so a saved trailer
-- comes back hitched.
--
-- A vehicle with no seat, like the trailer, has its brake on while
-- nothing tows it, so it stays where it's left. A towed vehicle with
-- nobody at its wheel has surge brakes: every tick it brakes as hard
-- as its tower does, and pulls its handbrake with it.
-- ============================================================

require("../shared/spawnlist")

local REACH = 6 -- How near you need to be, in meters.
local MEET = 1.5 -- How far apart a hitch and a tongue may be to hitch them, in meters.
local LOOK_AROUND = 8 -- How far from what you look at to look for its partner, in meters.
local BEHIND_WHEELS = 0.35 -- Without points: how far past the wheels they meet, in meters.
local HEAVIEST = 3 -- How many times its tower's weight a towed vehicle may be.
local SWING = 80 -- Degrees the trailer may swing off straight behind.
local TWIST = 35 -- Degrees it may roll against its tower.
local HOLDS = 40 -- How many times the towed vehicle's weight the hitch holds before it snaps.

type Pair = { tower: ServerEntity, towed: ServerEntity, gap: number }

local function pointOf(vehicle: ServerEntity, name: string): vector?
    local point = Models.points(vehicle.model)[name]
    return if point then point.offset else nil
end

-- Where the wheels end, front (+1) or back (-1), in the vehicle's own space.
local function pastTheWheels(vehicle: ServerEntity, side: number): vector
    local farthest: vector? = nil
    local reach = 0
    for _, wheel in vehicle.wheels or {} do
        local z = wheel.position.z * side + wheel.radius
        if not farthest or z > reach then
            farthest = wheel.position
            reach = z
        end
    end
    local height = if farthest then farthest.y else 0.4
    return vector.create(0, height, side * (reach + BEHIND_WHEELS))
end

local function hitchOf(vehicle: ServerEntity): vector
    return vehicle:toWorld(pointOf(vehicle, "hitch") or pastTheWheels(vehicle, -1))
end

local function tongueOf(vehicle: ServerEntity): vector
    return vehicle:toWorld(pointOf(vehicle, "tongue") or pastTheWheels(vehicle, 1))
end

-- The thing at a joint's other end from this vehicle.
local function otherEnd(joint: ServerJoint, vehicle: ServerEntity): ServerEntity?
    local other = if joint.first.id == vehicle.id then joint.second else joint.first
    return if other.id ~= vehicle.id then Entities.get(other.id) else nil
end

-- What this vehicle is hitched to, either way round.
local function hitchedTo(vehicle: ServerEntity): { ServerEntity }
    local partners = {}
    for _, joint in Physics.jointsOf(vehicle) do
        local other = otherEnd(joint, vehicle)
        if joint.kind == "ball" and other and other.isVehicle then
            table.insert(partners, other)
        end
    end
    return partners
end

local function closer(best: Pair?, tower: ServerEntity, towed: ServerEntity): Pair?
    local gap = vector.magnitude(hitchOf(tower) - tongueOf(towed))
    if gap > MEET or (best and best.gap <= gap) then
        return best
    end
    return { tower = tower, towed = towed, gap = gap }
end

-- The nearest pair this vehicle makes with another the player may change.
local function pairFor(player: ServerPlayer, vehicle: ServerEntity): Pair?
    local best: Pair? = nil
    for _, other in Physics.overlapSphere(vehicle.position, LOOK_AROUND) do
        if other.isVehicle and other ~= vehicle and other:allows(player) and #hitchedTo(other) == 0 then
            best = closer(best, other, vehicle)
            best = closer(best, vehicle, other)
        end
    end
    return best
end

local function setParked(vehicle: ServerEntity)
    if vehicle:isValid() and #(vehicle.seats or {}) == 0 then
        vehicle:drive({ brake = if #hitchedTo(vehicle) == 0 then 1 else 0 })
    end
end

local function hitch(pair: Pair)
    local towed = pair.towed
    towed.position += hitchOf(pair.tower) - tongueOf(towed)
    Physics.noCollide(pair.tower, towed)
    local joint = Physics.ball(pair.tower, towed, { pivot = hitchOf(pair.tower), swing = SWING, twist = TWIST })
    joint.strength = towed.mass * HOLDS
    setParked(towed)
end

local function unhitch(vehicle: ServerEntity)
    for _, partner in hitchedTo(vehicle) do
        for _, joint in Physics.jointsOf(vehicle) do
            local other = otherEnd(joint, vehicle)
            if other and other.id == partner.id and (joint.kind == "ball" or joint.kind == "no_collide") then
                joint:destroy()
            end
        end
        setParked(partner)
    end
    setParked(vehicle)
end

local HITCH_SOUND = "trailers:hitch"

Interactions.add("hitch", {
    text = "Hitch",
    group = "Vehicle",
    order = 20,
    range = REACH,
    canRun = function(player: ServerPlayer, target: ServerEntity)
        if not target.isVehicle or #hitchedTo(target) > 0 then
            return false
        end
        local pair = pairFor(player, target)
        if not pair then
            return false, "Back up to it first."
        end
        if pair.towed.mass > pair.tower.mass * HEAVIEST then
            return false, "That's too heavy to tow with this."
        end
        return true
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        local pair = pairFor(player, target)
        if pair then
            hitch(pair)
            Sounds.play(HITCH_SOUND, { position = hitchOf(pair.tower), caption = "A hitch clanks" })
        end
    end,
})

Interactions.add("unhitch", {
    text = "Unhitch",
    group = "Vehicle",
    order = 21,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return target.isVehicle and #hitchedTo(target) > 0
    end,
    run = function(_player: ServerPlayer, target: ServerEntity)
        unhitch(target)
        Sounds.play(HITCH_SOUND, { position = target.position, pitch = 1.2, caption = "A hitch clanks" })
    end,
})

-- ============================================================
-- Surge brakes
-- ============================================================
-- Which vehicle tows which is found again four times a second, from
-- the joints, so it holds for hitches made by the tool gun or brought
-- back from a save too. The tower is the one whose hitch meets the
-- other's tongue. Back on the throttle while rolling forward brakes,
-- so it counts as braking.

local FIND_EVERY = 0.25 -- Seconds.
local ROLLING = 0.5 -- Meters a second forward, past which back brakes.

type Tow = { tower: ServerEntity, towed: ServerEntity }

local vehicles: { [number]: ServerEntity } = {}
local tows: { Tow } = {}

local function towerOf(vehicle: ServerEntity): ServerEntity?
    for _, partner in hitchedTo(vehicle) do
        local asTowed = vector.magnitude(tongueOf(vehicle) - hitchOf(partner))
        local asTower = vector.magnitude(hitchOf(vehicle) - tongueOf(partner))
        if asTowed < asTower then
            return partner
        end
    end
    return nil
end

local function hasDriver(vehicle: ServerEntity): boolean
    for _, seat in vehicle.seats or {} do
        if seat.drives and seat.occupant then
            return true
        end
    end
    return false
end

-- The brakes are passed on each tick only while something tows.
local followTows: () -> ()

Timers.every(FIND_EVERY, function()
    tows = {}
    for id, vehicle in vehicles do
        if not vehicle:isValid() then
            vehicles[id] = nil
            continue
        end
        local tower = if hasDriver(vehicle) then nil else towerOf(vehicle)
        if tower then
            table.insert(tows, { tower = tower, towed = vehicle })
        end
    end
    followTows()
end)

local function brakingOf(tower: ServerEntity): (number, boolean)
    local controls = tower.controls
    if not controls then
        return 0, false
    end
    local brake = controls.brake or 0
    local throttle = controls.throttle or 0
    local forward = vector.dot(tower.velocity, tower:toWorldDirection(vector.create(0, 0, 1)))
    if throttle < 0 and forward > ROLLING then
        brake = math.max(brake, -throttle)
    end
    return brake, controls.handbrake == true
end

local tickListener: Connection? = nil

local function everyTick()
    for _, tow in tows do
        if tow.tower:isValid() and tow.towed:isValid() then
            local brake, handbrake = brakingOf(tow.tower)
            tow.towed:drive({ brake = brake, handbrake = handbrake })
        end
    end
end

function followTows()
    if #tows > 0 and not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    elseif #tows == 0 and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

-- A trailer left on its own keeps its brake on: one just spawned or
-- brought back, and one whose hitch snapped.
Events.EntitySpawned:connect(function(entity)
    if entity.isVehicle then
        vehicles[entity.id] = entity
        Timers.after(0, function()
            setParked(entity)
        end)
    end
end)

Events.JointBroken:connect(function(broken)
    if broken.kind == "ball" then
        setParked(broken.first)
        setParked(broken.second)
    end
end)

return {}
