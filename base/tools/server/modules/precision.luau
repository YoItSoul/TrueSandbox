--!strict

-- ============================================================
-- The tool gun: Precision
-- ============================================================
-- Building by eye is fiddly. Precision lets you place things
-- exactly:
--
--   Left click an object    -> pick it up for placing. It holds
--                              still (frozen) while you work.
--   Arrow keys              -> move it one grid step forward,
--                              back, left, or right, as you face
--   Page Up / Page Down     -> move it up or down one step
--   Shift + those keys      -> turn it one angle step instead
--   Home                    -> square it up: snap it to the grid
--                              and its turn to the angle step
--   Left click a surface    -> set it flush on that surface,
--                              standing up from it
--   Right click             -> let go
--   Middle mouse on a handle -> drag it along that world axis
--
-- Your game (client/modules/precision_view.luau) turns key
-- presses into "move", "turn", or "square" along a world axis and
-- sends them here; this file checks them and moves the object.
-- ============================================================

local Shared = require("../../shared/tools")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Settings and who is holding what
-- ============================================================

local SMALLEST_GRID, LARGEST_GRID = 0.01, 4 -- meters
local SMALLEST_ANGLE, LARGEST_ANGLE = 1, 90 -- degrees

type Settings = { grid: number, angle: number, leaveFrozen: boolean }
type Held = { object: ServerEntity, wasFrozen: boolean }

local playerSettings = PlayerSettings.new(function(): Settings
    return { grid = 0.25, angle = 15, leaveFrozen = true }
end)
local settingsOf = playerSettings.of
local heldByPlayer: { [string]: Held } = {}
-- Where the object stood when you began dragging a handle (section 5).
local dragStarts: { [ServerPlayer]: vector } = {}

-- Your game draws a box around what you hold, so it needs to know
-- which object that is. Only you can see this value.
local function share(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    player:setValue("toolPicked", if held then held.object else nil, { visibleTo = "owner" })
end

-- ============================================================
-- 2. Letting go and picking up
-- ============================================================
-- Letting go leaves the object frozen if you asked for that
-- (handy for building), and otherwise puts it back how it was.

local function letGo(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    dragStarts[player] = nil
    if not held then
        return
    end
    if held.object:isValid() then
        held.object.frozen = settingsOf(player).leaveFrozen or held.wasFrozen
    end
    heldByPlayer[player.matchId] = nil
    share(player)
end

local function pickUp(player: ServerPlayer, object: ServerEntity)
    letGo(player)
    heldByPlayer[player.matchId] = { object = object, wasFrozen = object.frozen }
    object.frozen = true
    share(player)
end

-- ============================================================
-- 3. Setting it flush on a surface
-- ============================================================
-- Two steps. First turn it so its own "up" points the way the
-- surface faces (the surface normal). Then slide it so the middle
-- of its bottom sits on the spot you clicked. `bounds` is its box
-- in its own space; `toWorldDirection` turns that box's bottom
-- into a direction in the world.

local UP = vector.create(0, 1, 0)

local function standUp(object: ServerEntity, normal: vector)
    local up = object:toWorldDirection(UP)
    local axis = vector.cross(up, normal)
    local turn = math.deg(math.acos(math.clamp(vector.dot(up, normal), -1, 1)))
    if vector.magnitude(axis) > 0.0001 then
        object:turn(axis, turn)
    elseif turn > 90 then
        object:turn(object:toWorldDirection(vector.create(1, 0, 0)), 180)
    end
end

local function setFlush(object: ServerEntity, point: vector, normal: vector)
    standUp(object, normal)
    local bounds = object.bounds
    local bottom = bounds.center - vector.create(0, bounds.size.y / 2, 0)
    object.position = point - object:toWorldDirection(bottom)
end

-- ============================================================
-- 4. Moving, turning, squaring up
-- ============================================================

local function roundTo(value: number, size: number): number
    return math.round(value / size) * size
end

-- Directions must be one world axis, like (0, 0, -1). Anything else
-- didn't come from the real tool, so it's ignored.
local function isAxis(direction: vector): boolean
    local parts = { direction.x, direction.y, direction.z }
    local count = 0
    for _, part in parts do
        if part ~= 0 and math.abs(part) ~= 1 then
            return false
        end
        count += math.abs(part)
    end
    return count == 1
end

local function square(object: ServerEntity, settings: Settings)
    local at, turned = object.position, object.rotation
    object.position = vector.create(roundTo(at.x, settings.grid), roundTo(at.y, settings.grid), roundTo(at.z, settings.grid))
    object.rotation = vector.create(roundTo(turned.x, settings.angle), roundTo(turned.y, settings.angle), roundTo(turned.z, settings.angle))
end

local function act(player: ServerPlayer, action: string, direction: vector)
    local held = heldByPlayer[player.matchId]
    if not held or not held.object:isValid() or not isAxis(direction) then
        return
    end
    local settings = settingsOf(player)
    if action == "move" then
        held.object.position += direction * settings.grid
    elseif action == "turn" then
        held.object:turn(direction, settings.angle)
    elseif action == "square" then
        square(held.object, settings)
    end
end

-- ============================================================
-- 5. Dragging a handle
-- ============================================================
-- Your game (client/modules/precision_handles.luau) sends how far
-- along an axis you've dragged, from where the drag began. We move
-- the object there, snapped to your grid, as long as you may still
-- change it, it stays within reach, and the drag isn't longer than
-- MOST_DRAG. Letting go puts the whole drag on your undo list as
-- one step.

local MOST_DRAG = 50 -- meters from where the drag began
local MOST_REACH = 60 -- meters from your eyes
local AXES = { vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1) }

local function endDrag(player: ServerPlayer, object: ServerEntity)
    local from = dragStarts[player]
    dragStarts[player] = nil
    if not from or vector.magnitude(object.position - from) < 0.0001 then
        return
    end
    Undo.add(player, {
        text = "Move",
        entities = { object },
        undo = function()
            if object:isValid() then
                object.position = from
            end
        end,
    })
end

local function drag(player: ServerPlayer, axis: number, distance: number, isDone: boolean)
    local held = heldByPlayer[player.matchId]
    local direction = AXES[axis]
    if not held or not held.object:isValid() or not direction or distance ~= distance then
        return
    end
    local object = held.object
    if not object:allows(player) then
        dragStarts[player] = nil
        return
    end
    local from = dragStarts[player] or object.position
    dragStarts[player] = from
    local step = roundTo(math.clamp(distance, -MOST_DRAG, MOST_DRAG), settingsOf(player).grid)
    local to = from + direction * step
    if vector.magnitude(to - player.eyePosition) <= MOST_REACH then
        object.position = to
    end
    if isDone then
        endDrag(player, object)
    end
end

-- ============================================================
-- 6. Left click
-- ============================================================
-- Precision does its own looking, because it also needs the floor
-- and other parts of the map, which other tools skip. It says
-- whether the click did something, so the tool gun knows whether
-- to wait before the next one (its waitSeconds).

local function use(player: ServerPlayer, reach: number): boolean
    local held = heldByPlayer[player.matchId]
    local ignore: { Entity | Player } = { player }
    if held and held.object:isValid() then
        table.insert(ignore, held.object)
    end
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = reach, ignore = ignore })
    if not hit then
        return false
    end
    local object = hit.entity
    local isMovable = object ~= nil and object:allows(player)
    if held and held.object:isValid() then
        setFlush(held.object, hit.point, hit.normal)
        return true
    elseif object and isMovable then
        pickUp(player, object)
        return true
    end
    return false
end

Net.listen(Shared.PrecisionAct, function(player, request)
    act(player, request.action, request.direction)
end)

Net.listen(Shared.PrecisionDrag, function(player, request)
    drag(player, request.axis, request.distance, request.done)
end)

Net.listen(Shared.PrecisionSettings, function(player, picked)
    local settings = settingsOf(player)
    settings.grid = math.clamp(picked.grid, SMALLEST_GRID, LARGEST_GRID)
    settings.angle = math.clamp(picked.angle, SMALLEST_ANGLE, LARGEST_ANGLE)
    settings.leaveFrozen = picked.leaveFrozen
end)

Events.PlayerLeft:connect(function(player)
    local held = heldByPlayer[player.matchId]
    if held and held.object:isValid() then
        held.object.frozen = settingsOf(player).leaveFrozen or held.wasFrozen
    end
    heldByPlayer[player.matchId] = nil
    dragStarts[player] = nil
end)

return table.freeze({
    use = use,
    letGo = letGo,
})
