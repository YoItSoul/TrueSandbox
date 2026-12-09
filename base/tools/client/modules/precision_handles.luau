--!strict

-- ============================================================
-- The tool gun: Precision's handles
-- ============================================================
-- While Precision holds an object, it gets two kinds of handle, one
-- of each for every world axis: x red, y green, z blue, as editors
-- usually color them.
--
--   Rings     go round the object, one about each axis. Dragging
--             one turns the object about that axis, through its
--             middle.
--   Arrows    stand out just past the rings. Dragging one slides
--             the object along that axis.
--
-- They're sized by how far away the object is, so they look the
-- same size on screen at any distance, and drawn on top, so walls
-- never hide them. The handle nearest the crosshair (or the
-- pointer, while the mouse is free) lights up. Hold the drag key
-- (the middle mouse button to start with) to grab it: the mouse is
-- freed, and as you move the pointer:
--
--   an arrow follows the point on its axis nearest the line under
--   the pointer;
--   a ring turns to follow the pointer round it: to the point on
--   the ring's own plane under the pointer while the ring faces you
--   well enough, so it turns exactly as far as you drag round it;
--   and by the pointer's angle round the ring's middle on screen
--   when you see the ring nearly edge-on, which stays steady there.
--
-- The server snaps moves to your grid and turns to your angle step,
-- and checks you may still change the object
-- (server/modules/precision.luau). Letting go ends the drag, one
-- step on your undo list.
-- ============================================================

local Shared = require("../../shared/tools")
local ToolGunFrames = require("./tool_gun_frames")

local AXES = { vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1) }
-- For each axis, two directions across it, for drawing its ring.
local ACROSS = {
    { vector.create(0, 1, 0), vector.create(0, 0, 1) },
    { vector.create(0, 0, 1), vector.create(1, 0, 0) },
    { vector.create(1, 0, 0), vector.create(0, 1, 0) },
}
local COLORS: { Color } = {
    { r = 0.9, g = 0.28, b = 0.3, a = 1 },
    { r = 0.25, g = 0.73, b = 0.31, a = 1 },
    { r = 0.3, g = 0.55, b = 1, a = 1 },
}
local LIT: Color = { r = 1, g = 0.76, b = 0.29, a = 1 }

-- Sizes, as a share of the distance to the object, and their limits.
local LENGTH_SHARE = 0.16
local SHORTEST, LONGEST = 0.25, 4 -- meters
local WIDTH_SHARE = 0.06 -- of an arrow's length
local TIP_SHARE = 0.18 -- of an arrow's length
local GAP_SHARE = 0.15 -- of an arrow's length, between the object and its rings
local RING_SEGMENTS = 40

-- How square to you a ring must be to follow its own plane.
local FACING_ENOUGH = 0.3
local HOVER_PIXELS = 16
local SEND_SECONDS = 0.05
local SMALLEST_SEND = 0.001 -- meters or degrees

local dragKey = Input.action("precision_drag", {
    keys = { "MouseMiddle" },
    title = "Precision: hold on a handle to drag the object",
    category = "Tool gun",
})

type Kind = "arrow" | "ring"
type Handle = { kind: Kind, axis: number, points: { vector }, length: number }
type Drag = {
    kind: Kind,
    axis: number,
    origin: vector,
    startAt: number,
    -- For a ring: whether it follows its own plane, and which way
    -- round the pointer goes for a positive turn.
    onPlane: boolean,
    sign: number,
    amount: number,
    sentAmount: number,
    sentAt: number,
}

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
-- The rings go round the object's farthest corner, so they clear it
-- whichever way it's turned, and the arrows start just past them.

local SIGNS = { -1, 1 }

local function farthestCorner(object: Entity, middle: vector): number
    local bounds = object.bounds
    local half = bounds.size / 2
    local farthest = 0
    for _, x in SIGNS do
        for _, y in SIGNS do
            for _, z in SIGNS do
                local corner = object:toWorld(bounds.center + vector.create(half.x * x, half.y * y, half.z * z))
                farthest = math.max(farthest, vector.magnitude(corner - middle))
            end
        end
    end
    return farthest
end

local function ringPoints(middle: vector, axis: number, radius: number): { vector }
    local first, second = ACROSS[axis][1], ACROSS[axis][2]
    local points = {}
    for step = 0, RING_SEGMENTS do
        local angle = step / RING_SEGMENTS * math.pi * 2
        table.insert(points, middle + (first * math.cos(angle) + second * math.sin(angle)) * radius)
    end
    return points
end

local function middleOf(object: Entity): vector
    return object:toWorld(object.bounds.center)
end

local function handlesOf(object: Entity): { Handle }
    local middle = middleOf(object)
    local length = math.clamp(vector.magnitude(middle - LocalPlayer.eyePosition) * LENGTH_SHARE, SHORTEST, LONGEST)
    local radius = farthestCorner(object, middle) + length * GAP_SHARE
    local handles: { Handle } = {}
    for axis, direction in AXES do
        local ring: Handle = { kind = "ring", axis = axis, points = ringPoints(middle, axis, radius), length = length }
        local from = middle + direction * (radius + length * GAP_SHARE)
        local arrow: Handle = { kind = "arrow", axis = axis, points = { from, from + direction * length }, length = length }
        table.insert(handles, ring)
        table.insert(handles, arrow)
    end
    return handles
end

-- ============================================================
-- 2. Which handle is under the pointer
-- ============================================================
-- Each handle's lines on screen, and how far the pointer (or the
-- crosshair, the middle of the screen) is from the nearest of them.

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

local function pixelsFromHandle(point: Point2, handle: Handle): number
    local nearest = math.huge
    local last = Cameras.toScreen(handle.points[1])
    for at = 2, #handle.points do
        local next = Cameras.toScreen(handle.points[at])
        if last and next then
            nearest = math.min(nearest, pixelsFrom(point, last, next))
        end
        last = next
    end
    return nearest
end

local function hovered(handles: { Handle }): Handle?
    local point = aimPoint()
    local best, bestPixels = nil, HOVER_PIXELS
    for _, handle in handles do
        local pixels = pixelsFromHandle(point, handle)
        if pixels < bestPixels then
            best, bestPixels = handle, pixels
        end
    end
    return best
end

-- ============================================================
-- 3. How far the pointer has dragged
-- ============================================================
-- An arrow: the point on the axis line nearest the line under the
-- pointer (the usual closest points of two lines). Looking straight
-- down the axis there's no good answer, so we wait.
-- A ring: the pointer's angle round the ring's middle on screen, in
-- degrees. Screen y runs down, so a turn the way a clock goes there
-- is a positive angle.

local function alongAxis(origin: vector, direction: vector, ray: Ray): number?
    local toOrigin = origin - ray.origin
    local facing = vector.dot(direction, ray.direction)
    local apart = 1 - facing * facing
    if apart < 1e-3 then
        return nil
    end
    return (facing * vector.dot(ray.direction, toOrigin) - vector.dot(direction, toOrigin)) / apart
end

local function angleRound(origin: vector, point: Point2): number?
    local middle = Cameras.toScreen(origin)
    if not middle then
        return nil
    end
    return math.deg(math.atan2(point.y - middle.y, point.x - middle.x))
end

-- The pointer's angle round a ring on the ring's own plane: where
-- the line under the pointer meets the plane, measured from the
-- ring's first direction across toward its second, which is a
-- positive turn about the axis.
local function angleOnPlane(origin: vector, axis: number, ray: Ray): number?
    local normal = AXES[axis]
    local facing = vector.dot(ray.direction, normal)
    if math.abs(facing) < 1e-3 then
        return nil
    end
    local hit = ray.origin + ray.direction * (vector.dot(origin - ray.origin, normal) / facing)
    local out = hit - origin
    return math.deg(math.atan2(vector.dot(out, ACROSS[axis][2]), vector.dot(out, ACROSS[axis][1])))
end

local function facesYou(origin: vector, axis: number): boolean
    local toEye = vector.normalize(LocalPlayer.eyePosition - origin)
    return math.abs(vector.dot(AXES[axis], toEye)) >= FACING_ENOUGH
end

-- The smallest change from one angle to the next, so a drag can go
-- round more than once.
local function turnedBy(from: number, to: number): number
    return (to - from + 540) % 360 - 180
end

-- ============================================================
-- 4. Dragging
-- ============================================================

local function send(drag: Drag, isDone: boolean)
    if drag.kind == "ring" then
        Net.send(Shared.PrecisionTurnDrag, { axis = drag.axis, degrees = drag.amount * drag.sign, done = isDone })
    else
        Net.send(Shared.PrecisionDrag, { axis = drag.axis, distance = drag.amount, done = isDone })
    end
    drag.sentAmount = drag.amount
    drag.sentAt = Timers.now()
end

-- Seen from the side the axis points to, a positive turn about it
-- goes the other way from a clock; seen from behind, the same way.
local function ringSign(origin: vector, axis: number): number
    local toEye = LocalPlayer.eyePosition - origin
    return if vector.dot(AXES[axis], toEye) >= 0 then -1 else 1
end

local function startingAt(handle: Handle, origin: vector, point: Point2, onPlane: boolean): number?
    local ray = Cameras.rayAt(point)
    if handle.kind == "ring" and onPlane then
        return if ray then angleOnPlane(origin, handle.axis, ray) else nil
    elseif handle.kind == "ring" then
        return angleRound(origin, point)
    end
    return if ray then alongAxis(origin, AXES[handle.axis], ray) else nil
end

local function startDrag(object: Entity)
    local handle = hovered(handlesOf(object))
    if not handle then
        return
    end
    local origin = middleOf(object)
    local onPlane = facesYou(origin, handle.axis)
    local startAt = startingAt(handle, origin, aimPoint(), onPlane)
    if not startAt then
        return
    end
    Input.freeMouse()
    dragging = {
        kind = handle.kind,
        axis = handle.axis,
        origin = origin,
        startAt = startAt,
        onPlane = onPlane,
        sign = if onPlane then 1 else ringSign(origin, handle.axis),
        amount = 0,
        sentAmount = 0,
        sentAt = Timers.now(),
    }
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

local function followRing(drag: Drag)
    local angle: number? = nil
    if drag.onPlane then
        local ray = Cameras.rayAt()
        angle = if ray then angleOnPlane(drag.origin, drag.axis, ray) else nil
    else
        local pointer = Input.pointer()
        angle = if pointer then angleRound(drag.origin, pointer) else nil
    end
    if angle then
        drag.amount += turnedBy(drag.startAt, angle)
        drag.startAt = angle
    end
end

local function followArrow(drag: Drag)
    local ray = Cameras.rayAt()
    local at = if ray then alongAxis(drag.origin, AXES[drag.axis], ray) else nil
    if at then
        drag.amount = at - drag.startAt
    end
end

local function followPointer(drag: Drag)
    if drag.kind == "ring" then
        followRing(drag)
    else
        followArrow(drag)
    end
    local isDue = Timers.now() - drag.sentAt >= SEND_SECONDS
    if isDue and math.abs(drag.amount - drag.sentAmount) >= SMALLEST_SEND then
        send(drag, false)
    end
end

-- ============================================================
-- 5. Drawing
-- ============================================================

local function drawHandle(handle: Handle, isLit: boolean)
    local color = if isLit then LIT else COLORS[handle.axis]
    local options = { color = color, width = handle.length * WIDTH_SHARE * (if handle.kind == "ring" then 0.6 else 1), onTop = true }
    for at = 2, #handle.points do
        Lines.draw(handle.points[at - 1], handle.points[at], options)
    end
    if handle.kind ~= "arrow" then
        return
    end
    local tip = handle.points[2]
    local direction = AXES[handle.axis]
    local side = if handle.axis == 2 then AXES[1] else AXES[2]
    local back = tip - direction * (handle.length * TIP_SHARE)
    for _, sign in SIGNS do
        Lines.draw(tip, back + side * (sign * handle.length * TIP_SHARE * 0.6), options)
    end
end

local function draw(object: Entity)
    local handles = handlesOf(object)
    local drag = dragging
    local lit = hovered(handles)
    for _, handle in handles do
        local isLit = if drag then handle.kind == drag.kind and handle.axis == drag.axis else handle == lit
        drawHandle(handle, isLit)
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
    local function everyFrame()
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
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
