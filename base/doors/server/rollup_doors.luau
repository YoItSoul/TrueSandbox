--!strict

-- ============================================================
-- Roll-up doors
-- ============================================================
-- A steel shutter for loading bays and garages. Use it (E) and it
-- rolls up out of the way, or back down. It never locks. Maps place
-- them; anything spawned as doors:rollup_door, or tagged
-- "rollup_door", works.
--
-- doors:rollup_door is a kind of entity (Entities.define), named like
-- its model. Where it stands shut and how far up it is are values on
-- it, so one back from a save, or still in the world when this mod
-- reloads, rolls from the same place.

local sounds = require("./modules/door_sounds")

local MODEL = "doors:rollup_door"
local TAG = "rollup_door"
local REACH = 3.0 -- How close you have to be, in meters.
local RISE = 3.2 -- How far it rolls up, in meters, leaving its bottom edge showing.
local SPEED = 1.3 -- Meters a second.

type Shutter = {
    entity: ServerEntity,
    -- Where it stands shut. It only ever moves up from there.
    closed: vector,
    lift: number,
    target: number,
    rolling: SoundHandle?,
}

local shutters: { [number]: Shutter } = {}
-- The shutters on the move, and FixedUpdate listened to only while
-- there are any, so shutters standing still cost the tick nothing.
local moving: { [number]: Shutter } = {}
local moveListener: Connection? = nil

-- Shutters roll on the physics step, so they take as long at any
-- frame rate.
local function moveStep(deltaSeconds: number)
    for id, shutter in moving do
        -- A removed shutter is let go of in EntityRemoved.
        if not shutter.entity:isValid() then
            moving[id] = nil
        elseif shutter.lift ~= shutter.target then
            local step = SPEED * deltaSeconds
            shutter.lift += math.clamp(shutter.target - shutter.lift, -step, step)
            shutter.entity.position = shutter.closed + vector.create(0, shutter.lift, 0)
            shutter.entity:setValue("lift", shutter.lift)
            if shutter.lift == shutter.target and shutter.rolling then
                shutter.rolling:stop()
                shutter.rolling = nil
                Sounds.play(sounds.shutterStop, { position = shutter.entity.position })
            end
        end
        if shutter.lift == shutter.target then
            moving[id] = nil
        end
    end
    if next(moving) == nil and moveListener then
        moveListener:disconnect()
        moveListener = nil
    end
end

local function startMoving(shutter: Shutter)
    moving[shutter.entity.id] = shutter
    if not moveListener then
        moveListener = Events.FixedUpdate:connect(moveStep)
    end
end

local function closedAt(entity: ServerEntity): vector
    local stored = entity:getValue("closed", {} :: { [string]: JsonValue })
    local x, y, z = stored.x, stored.y, stored.z
    if type(x) == "number" and type(y) == "number" and type(z) == "number" then
        return vector.create(x, y, z)
    end
    local closed = entity.position
    entity:setValue("closed", { x = closed.x, y = closed.y, z = closed.z })
    return closed
end

local function remember(entity: ServerEntity)
    -- Another mod may have destroyed it the moment it spawned.
    if not entity:isValid() or shutters[entity.id] then
        return
    end
    entity.frozen = true
    if not entity:hasTag(TAG) then
        entity:addTag(TAG)
    end
    local lift = entity:getValue("lift", 0)
    local target = entity:getValue("target", 0)
    local shutter: Shutter = { entity = entity, closed = closedAt(entity), lift = lift, target = target }
    shutters[entity.id] = shutter
    -- One back from a save in the middle of rolling finishes it.
    if lift ~= target then
        startMoving(shutter)
    end
    entity.usable = true
    entity.useText = if target > 0 then "Lower" else "Raise"
end

Entities.define("rollup_door", {
    model = MODEL,
    tags = { TAG },
    frozen = true,
    usable = true,
    useText = "Raise",
    onSpawned = remember,
})

-- Any other model tagged "rollup_door" works too, without the kind.
Events.EntitySpawned:connect(function(entity)
    if entity.kind == nil and (entity.model == MODEL or entity:hasTag(TAG)) then
        remember(entity)
    end
end)

local function forget(id: number)
    local shutter = shutters[id]
    if shutter and shutter.rolling then
        shutter.rolling:stop()
    end
    shutters[id] = nil
    moving[id] = nil
end

Events.EntityRemoved:connect(function(entity)
    forget(entity.id)
end)


local DOORWAY_CONE = math.cos(math.rad(40))

-- A raised shutter is above your eyes, so looking at its doorway counts.
local function doorwayInSight(player: ServerPlayer): Shutter?
    local nearest: Shutter? = nil
    local nearestDistance = REACH
    for _, shutter in shutters do
        local at = shutter.closed
        local toward = vector.create(at.x, player.eyePosition.y, at.z) - player.eyePosition
        local distance = vector.magnitude(toward)
        local isAhead = distance > 0 and vector.dot(toward / distance, player.lookDirection) >= DOORWAY_CONE
        if shutter.target > 0 and isAhead and distance < nearestDistance then
            nearest, nearestDistance = shutter, distance
        end
    end
    return nearest
end

-- The shutter the player looks at, close enough to reach. One destroyed
-- a moment ago is still listed until EntityRemoved, so it's checked.
local function shutterInSight(player: ServerPlayer): Shutter?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = REACH, ignore = { player } })
    local shutter = if hit and hit.entity then shutters[hit.entity.id] else nil
    shutter = shutter or doorwayInSight(player)
    return if shutter and shutter.entity:isValid() then shutter else nil
end

Events.PlayerUsed:connect(function(player, used)
    if used and not shutters[used.id] then
        return
    end
    local shutter = if player.isAlive then shutterInSight(player) else nil
    if not shutter then
        return
    end
    shutter.target = if shutter.target > 0 then 0 else RISE
    shutter.entity:setValue("target", shutter.target)
    shutter.entity.useText = if shutter.target > 0 then "Lower" else "Raise"
    if not shutter.rolling then
        shutter.rolling = Sounds.play(sounds.shutterRoll, { position = shutter.entity.position, looping = true })
    end
    startMoving(shutter)
    Messages.post(if shutter.target > 0 then "doors:opened" else "doors:closed", { door = shutter.entity.id, player = player.matchId })
end)
