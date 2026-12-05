--!strict

-- ============================================================
-- The tool gun: Precision's handles
-- ============================================================
-- While Precision holds an object, three handles stand out from
-- its middle, one along each world axis: x red, y green, z blue,
-- as editors usually color them. Each starts just past the object
-- and ends in a small arrowhead, and they're sized by how far away
-- the object is, so they look the same size on screen at any
-- distance. They're drawn on top, so walls never hide them.
--
-- The handle nearest the crosshair (or the pointer, while the mouse
-- is free) lights up. Hold the drag key (the middle mouse button to
-- start with) to grab it: the mouse is freed, and as you move the
-- pointer the object slides along that axis, to the point on the
-- axis nearest the line under the pointer. The server snaps it to
-- your grid and checks you may still move it
-- (server/modules/precision.luau). Letting go ends the drag, one
-- step on your undo list.
-- ============================================================

local Shared = require("../../shared/tools")

local AXES = { vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1) }
local COLORS: { Color } = {
    { r = 0.9, g = 0.28, b = 0.3, a = 1 },
    { r = 0.25, g = 0.73, b = 0.31, a = 1 },
    { r = 0.3, g = 0.55, b = 1, a = 1 },
}
local LIT: Color = { r = 1, g = 0.76, b = 0.29, a = 1 }

-- Sizes, as a share of the distance to the object, and their limits.
local LENGTH_SHARE = 0.16
local SHORTEST, LONGEST = 0.25, 4 -- meters
local WIDTH_SHARE = 0.06 -- of a handle's length
local TIP_SHARE = 0.18 -- of a handle's length
local GAP_SHARE = 0.15 -- between the object's box and a handle

local HOVER_PIXELS = 16
local SEND_SECONDS = 0.05
local SMALLEST_SEND = 0.001 -- meters

local dragKey = Input.action("precision_drag", {
    keys = { "MouseMiddle" },
    title = "Precision: hold on a handle to drag the object",
    category = "Tool gun",
})

type Handle = { axis: number, from: vector, to: vector, length: number }
type Drag = { axis: number, origin: vector, startAt: number, distance: number, sentDistance: number, sentAt: number }

local dragging: Drag? = nil

local function pickedObject(): Entity?
    if not LocalPlayer:isValid() then
        return nil
    end
    return LocalPlayer:getEntity("toolPicked")
end

-- ============================================================
-- 1. Where the handles are
-- ============================================================
-- Each starts past the farthest corner of the object's box along
-- its axis, so the three don't meet under the crosshair.

local SIGNS = { -1, 1 }

local function corners(object: Entity): { vector }
    local bounds = object.bounds
    local half = bounds.size / 2
    local points = {}
    for _, x in SIGNS do
        for _, y in SIGNS do
            for _, z in SIGNS do
                table.insert(points, object:toWorld(bounds.center + vector.create(half.x * x, half.y * y, half.z * z)))
            end
        end
    end
    return points
end

local function handlesOf(object: Entity): { Handle }
    local middle = object:toWorld(object.bounds.center)
    local length = math.clamp(vector.magnitude(middle - LocalPlayer.eyePosition) * LENGTH_SHARE, SHORTEST, LONGEST)
    local points = corners(object)
    local handles = {}
    for axis, direction in AXES do
        local reach = 0
        for _, point in points do
            reach = math.max(reach, vector.dot(point - middle, direction))
        end
        local from = middle + direction * (reach + length * GAP_SHARE)
        table.insert(handles, { axis = axis, from = from, to = from + direction * length, length = length })
    end
    return handles
end

-- ============================================================
-- 2. Which handle is under the pointer
-- ============================================================
-- Each handle's ends on screen, and how far the pointer (or the
-- crosshair, the middle of the screen) is from the line between.

local function aimPoint(): Point2
    local pointer = Input.pointer()
    if pointer then
        return pointer
    end
    local width, height = UI.screenSize()
    return { x = width / 2, y = height / 2 }
end

local function pixelsFrom(point: Point2, from: Point2, to: Point2): number
    local along = vector.create(to.x - from.x, to.y - from.y, 0)
    local toPoint = vector.create(point.x - from.x, point.y - from.y, 0)
    local lengthSquared = vector.dot(along, along)
    local share = if lengthSquared > 0 then math.clamp(vector.dot(toPoint, along) / lengthSquared, 0, 1) else 0
    return vector.magnitude(toPoint - along * share)
end

local function hoveredAxis(handles: { Handle }): number?
    local point = aimPoint()
    local best, bestPixels = nil, HOVER_PIXELS
    for _, handle in handles do
        local from, to = Cameras.toScreen(handle.from), Cameras.toScreen(handle.to)
        if from and to then
            local pixels = pixelsFrom(point, from, to)
            if pixels < bestPixels then
                best, bestPixels = handle.axis, pixels
            end
        end
    end
    return best
end

-- ============================================================
-- 3. How far along the axis
-- ============================================================
-- The point on the axis line nearest the line under the pointer:
-- the usual closest points of two lines. Looking straight down the
-- axis there's no good answer, so we wait.

local function alongAxis(origin: vector, direction: vector, ray: Ray): number?
    local toOrigin = origin - ray.origin
    local facing = vector.dot(direction, ray.direction)
    local apart = 1 - facing * facing
    if apart < 1e-3 then
        return nil
    end
    return (facing * vector.dot(ray.direction, toOrigin) - vector.dot(direction, toOrigin)) / apart
end

-- ============================================================
-- 4. Dragging
-- ============================================================

local function send(drag: Drag, isDone: boolean)
    Net.send(Shared.PrecisionDrag, { axis = drag.axis, distance = drag.distance, done = isDone })
    drag.sentDistance = drag.distance
    drag.sentAt = Timers.now()
end

local function startDrag(object: Entity)
    local axis = hoveredAxis(handlesOf(object))
    local ray = Cameras.rayAt(aimPoint())
    if not axis or not ray then
        return
    end
    local origin = object:toWorld(object.bounds.center)
    local startAt = alongAxis(origin, AXES[axis], ray)
    if not startAt then
        return
    end
    Input.freeMouse()
    dragging = { axis = axis, origin = origin, startAt = startAt, distance = 0, sentDistance = 0, sentAt = Timers.now() }
end

local function stopDrag()
    local drag = dragging
    if not drag then
        return
    end
    dragging = nil
    send(drag, true)
    Input.captureMouse()
end

local function followPointer(drag: Drag)
    local ray = Cameras.rayAt()
    local at = if ray then alongAxis(drag.origin, AXES[drag.axis], ray) else nil
    if at then
        drag.distance = at - drag.startAt
    end
    local isDue = Timers.now() - drag.sentAt >= SEND_SECONDS
    if isDue and math.abs(drag.distance - drag.sentDistance) >= SMALLEST_SEND then
        send(drag, false)
    end
end

-- ============================================================
-- 5. Drawing
-- ============================================================

local function drawHandle(handle: Handle, isLit: boolean)
    local color = if isLit then LIT else COLORS[handle.axis]
    local width = handle.length * WIDTH_SHARE
    Lines.draw(handle.from, handle.to, { color = color, width = width, onTop = true })
    local direction = AXES[handle.axis]
    local side = if handle.axis == 2 then AXES[1] else AXES[2]
    local back = handle.to - direction * (handle.length * TIP_SHARE)
    for _, sign in SIGNS do
        Lines.draw(handle.to, back + side * (sign * handle.length * TIP_SHARE * 0.6), { color = color, width = width, onTop = true })
    end
end

local function draw(object: Entity)
    local handles = handlesOf(object)
    local drag = dragging
    local lit = if drag then drag.axis else hoveredAxis(handles)
    for _, handle in handles do
        drawHandle(handle, handle.axis == lit)
    end
end

-- ============================================================
-- 6. Hooking it up
-- ============================================================
-- `isActive` comes from client/tools.luau: true while the tool gun
-- is out with Precision picked.

local function start(isActive: () -> boolean)
    dragKey.pressed:connect(function()
        local object = pickedObject()
        if isActive() and object and not dragging then
            startDrag(object)
        end
    end)
    dragKey.released:connect(stopDrag)
    Events.Update:connect(function()
        local object = pickedObject()
        if not (object and isActive()) then
            stopDrag()
            return
        end
        local drag = dragging
        if drag then
            followPointer(drag)
        end
        draw(object)
    end)
end

return table.freeze({ start = start })
