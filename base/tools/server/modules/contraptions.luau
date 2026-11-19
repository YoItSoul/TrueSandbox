--!strict

-- ============================================================
-- The tool gun: balloons and thrusters
-- ============================================================
-- Two whip tools leave something behind that keeps working:
--
--   - a balloon, tied on with a rope, that keeps pulling up
--   - a thruster, welded on a side, that keeps pushing
--
-- This file is a module (it lives in a subfolder, so the game
-- doesn't run it on its own). server/tools.luau requires it and
-- calls these functions when you whip something.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local BALLOON_LIFT = 60 -- How hard each balloon pulls up, in newtons. About 6 kg.
local BALLOON_STRING = 1.5 -- How long a balloon's string is, in meters.
local GRAVITY = 9.8
local NOZZLE_TIP = vector.create(0, 0.2, 0) -- Where the flame starts, in the thruster model's own space.
local UP = vector.create(0, 1, 0)
local WEAKEST_THRUSTER = 50 -- Thruster strength limits, in newtons.
local STRONGEST_THRUSTER = 500

-- ============================================================
-- 2. Balloons
-- ============================================================
-- A balloon floats just above the object, tied on with a rope.
-- Section 4 makes it float.

local balloons: { [number]: ServerEntity } = {}

local function tieBalloon(owner: ServerPlayer, object: ServerEntity): ServerEntity
    local floating = Entities.spawn("tool_balloon", object.position + vector.create(0, BALLOON_STRING, 0), { owner = owner })
    Physics.rope(object, floating, { length = BALLOON_STRING })
    balloons[floating.id] = floating
    return floating
end

-- ============================================================
-- 3. Thrusters
-- ============================================================
-- A thruster is a small model welded where you whipped, its nozzle
-- pointing out of the surface. It pushes itself the other way, and
-- the weld passes that on, so a thruster off to one side spins the
-- object like a real one would. Remove it like any other object.
-- The flame's spot and the push are stored in the thruster's own
-- space so they turn with it. A thruster with a key only runs when
-- that key says so (see key_binds.luau); one without a key is
-- always on.

export type ThrusterSettings = { force: number, key: string, toggles: boolean }

-- Each player's thruster settings, from the tool menu. They only
-- change thrusters fitted afterwards, so ones already placed keep
-- their key.
local thrusterSettings = PlayerSettings.new(function(): ThrusterSettings
    return { force = 150, key = "", toggles = false }
end)

Net.listen(Shared.ThrusterSettings, function(player, wanted)
    thrusterSettings.set(player, {
        force = math.clamp(wanted.force, WEAKEST_THRUSTER, STRONGEST_THRUSTER),
        key = string.sub(wanted.key, 1, 24),
        toggles = wanted.toggles,
    })
end)

type Thruster = {
    id: number,
    owner: string,
    object: ServerEntity,
    point: vector,
    push: vector,
    force: number,
    running: boolean,
}

local thrusters: { Thruster } = {}
local nextThrusterId = 1

local function messageOf(fitted: Thruster)
    return {
        id = fitted.id,
        entity = fitted.object.id,
        point = fitted.point,
        push = fitted.push,
        running = fitted.running,
    }
end

local function coordinates(point: vector): JsonValue
    return { x = point.x, y = point.y, z = point.z }
end

-- Every object with thrusters keeps a list of them in a value that
-- everyone can see. Messages tell players who are here now; the
-- value is there for players who join later.
local function storeThrustersOf(object: ServerEntity)
    if not object:isValid() then
        return
    end
    local stored: { [string]: JsonValue } = {}
    for _, fitted in thrusters do
        if fitted.object == object then
            stored[tostring(fitted.id)] = {
                point = coordinates(fitted.point),
                push = coordinates(fitted.push),
                running = fitted.running,
            }
        end
    end
    object:setValue("thrusters", if next(stored) then stored else nil, { visibleTo = "everyone" })
end

-- Starts or stops a thruster, and tells everyone so its flame
-- lights up or goes out.
local function setRunning(fitted: Thruster, running: boolean)
    fitted.running = running
    Net.broadcast(Shared.ThrusterSwitched, { id = fitted.id, running = running })
    storeThrustersOf(fitted.object)
end

-- The model's nozzle points up (+Y), so we turn up to face away
-- from the surface. Straight down needs a half turn around any
-- sideways axis.
local function standOut(thruster: ServerEntity, facing: vector)
    local axis = vector.cross(UP, facing)
    if vector.magnitude(axis) > 0.001 then
        thruster:turn(vector.normalize(axis), math.deg(math.acos(math.clamp(vector.dot(UP, facing), -1, 1))))
    elseif vector.dot(UP, facing) < 0 then
        thruster:turn(vector.create(1, 0, 0), 180)
    end
end

local function fitThruster(owner: ServerPlayer, object: ServerEntity, spot: vector, facing: vector): ServerEntity
    local settings = thrusterSettings.of(owner)
    local thruster = Entities.spawn("tool_thruster", spot, { owner = owner })
    standOut(thruster, facing)
    Physics.weld(object, thruster)
    local fitted: Thruster = {
        id = nextThrusterId,
        owner = owner.matchId,
        object = thruster,
        point = NOZZLE_TIP,
        push = -UP,
        force = settings.force,
        running = settings.key == "",
    }
    nextThrusterId += 1
    table.insert(thrusters, fitted)
    Net.broadcast(Shared.Thrusted, messageOf(fitted))
    thruster:addTag("thrusted")
    storeThrustersOf(thruster)
    if settings.key ~= "" then
        KeyBinds.bind(owner, settings.key, settings.toggles, function()
            return table.find(thrusters, fitted) ~= nil and fitted.object:isValid()
        end, function(active)
            setRunning(fitted, active)
        end)
    end
    return thruster
end

-- ============================================================
-- 4. Every physics step
-- ============================================================
-- Each balloon gets a small push up: enough to hold up its own
-- weight, plus BALLOON_LIFT. The rope passes the pull on to
-- whatever it's tied to. Each running thruster pushes its object
-- the way it points right now. Removed things are forgotten.

local function liftBalloons(deltaSeconds: number)
    for id, floating in balloons do
        if floating:isValid() then
            local upward = floating.mass * GRAVITY + BALLOON_LIFT
            floating:applyImpulse(vector.create(0, upward * deltaSeconds, 0))
        else
            balloons[id] = nil
        end
    end
end

local function pushThrusters(deltaSeconds: number)
    for index = #thrusters, 1, -1 do
        local fitted = thrusters[index]
        if not fitted.object:isValid() then
            table.remove(thrusters, index)
        elseif fitted.running then
            local push = fitted.object:toWorldDirection(fitted.push)
            fitted.object:applyImpulse(push * fitted.force * deltaSeconds)
        end
    end
end

Events.FixedUpdate:connect(function(deltaSeconds)
    liftBalloons(deltaSeconds)
    pushThrusters(deltaSeconds)
end)

return table.freeze({
    tieBalloon = tieBalloon,
    fitThruster = fitThruster,
})
