--!strict

-- ============================================================
-- The tool gun: Pose on your screen
-- ============================================================
-- While Pose holds a ragdoll, this marks the bone you picked and
-- turns your keys and mouse into requests the server makes
-- (server/modules/posing.luau):
--
--   Arrows              turn the bone left and right (around up),
--                       and forward and back (around your side)
--   Page Up / Down      turn it around the way you look
--   Middle mouse, held  turn it with the mouse: across turns it
--                       around up, up and down around your side
--   Shift + those keys  move the whole body instead
--   End                 freeze or free the bone (Shift: the body)
--   M                   mirror the pose, left for right
--   Home                back to the model's own pose
--
-- Those are the starting keys of named actions, so players can
-- change them in the settings window. Turns go around the way you
-- look along the ground, so "left" is left on your screen. Moves
-- go along the world direction closest to that, so they land on
-- the grid, as Precision's do.
-- ============================================================

local Shared = require("../../shared/tools")
local Pad = require("./pad")
local ToolGunFrames = require("./tool_gun_frames")

local MARK_COLOR = { r = 0.35, g = 0.85, b = 1, a = 1 }
local MARK_LINE: LineOptions = { width = 0.025, color = MARK_COLOR }
local CROSS_LINE: LineOptions = { width = 0.02, color = MARK_COLOR }
local MARK_SIZE = 0.05 -- meters, for a bone with nothing below it
local DEGREES_PER_PIXEL = 0.4
-- A mouse turn goes to the server 20 times a second, or every tick on a server that ticks slower.
local SEND_EVERY_SECONDS = 0.05
local ROUNDING_SECONDS = 1e-6
local SMALLEST_SEND = 0.05 -- degrees
local UP = vector.create(0, 1, 0)

-- Every key is a named action in the settings window's Tool gun list,
-- some with a controller button too.
local function poseAction(name: string, key: KeyName, label: string, button: ControllerButton?): InputAction
    local options: InputActionOptions = {
        keys = { key },
        buttons = if button then { button } else nil,
        title = `Pose: {label}`,
        category = "Tool gun",
    }
    return Input.action(`pose_{name}`, options)
end

local moving = poseAction("move", "Shift", "hold to move the whole body instead")
local dragging = poseAction("drag", "MouseMiddle", "hold to turn with the mouse")
local reaching = poseAction("reach", "Alt", "hold to move a hand or foot instead, bending its limb")
local METERS_PER_DEGREE = 0.004 -- how far a reach drag moves for the mouse's travel

local function pickedRagdoll(): Entity?
    if not LocalPlayer:isValid() then
        return nil
    end
    return LocalPlayer:getEntity("toolPicked")
end

local function pickedBone(): EntityBone?
    local ragdoll = pickedRagdoll()
    if not ragdoll then
        return nil
    end
    local name = LocalPlayer:getValue("toolPickedBone")
    return if type(name) == "string" then ragdoll:getBone(name) else nil
end

local function send(action: string, axis: vector, degrees: number?)
    Net.send(Shared.PoseAct, { action = action, axis = axis, degrees = degrees or 0 })
end

-- ============================================================
-- 1. Which way is which
-- ============================================================
-- Forward is where you look along the ground. Turns use it as it
-- is; moves snap it to the nearest world direction.

local function flatForward(): vector
    local look = LocalPlayer.lookDirection
    local flat = vector.create(look.x, 0, look.z)
    if vector.magnitude(flat) < 0.001 then
        return vector.create(0, 0, -1)
    end
    return vector.normalize(flat)
end

local function snapped(direction: vector): vector
    if math.abs(direction.x) > math.abs(direction.z) then
        return vector.create(math.sign(direction.x), 0, 0)
    end
    return vector.create(0, 0, if direction.z < 0 then -1 else 1)
end

local function axesOf(forward: vector): { [string]: vector }
    local right = vector.cross(forward, UP)
    return { forward = forward, back = -forward, right = right, left = -right, up = UP, down = -UP }
end

-- Left and right turn around up; forward and back tip the bone
-- away from you and toward you; Page Up and Down roll it.
local function turnAxisFor(nudge: string): vector
    local forward = flatForward()
    local right = vector.cross(forward, UP)
    local turns: { [string]: vector } = {
        left = UP,
        right = -UP,
        forward = -right,
        back = right,
        up = forward,
        down = -forward,
    }
    return turns[nudge]
end

local function onNudge(nudge: string)
    if reaching:isDown() then
        send("reach", axesOf(snapped(flatForward()))[nudge])
    elseif moving:isDown() then
        send("move", axesOf(snapped(flatForward()))[nudge])
    else
        send("turn", turnAxisFor(nudge))
    end
end

-- ============================================================
-- 2. Turning with the mouse
-- ============================================================
-- Holding the drag button frees the pointer, so the view stays
-- put, and the pointer's travel turns the bone instead. Travel
-- adds up between sends, so a turn is as far at any frame rate.

local lastPointer: Point2? = nil
local acrossDegrees, upDegrees = 0, 0
local secondsSinceSend = 0

local function startDrag()
    Input.freeMouse()
    lastPointer = UI.mouse()
    acrossDegrees, upDegrees = 0, 0
end

local function sendDrag()
    local forward = flatForward()
    local right = vector.cross(forward, UP)
    -- With the reach key held, the pointer's travel moves the hand or
    -- foot across your view instead: right and up as you see them.
    if reaching:isDown() then
        local offset = (right * acrossDegrees - UP * upDegrees) * METERS_PER_DEGREE
        local meters = vector.magnitude(offset)
        if meters >= 0.001 then
            send("reachDrag", offset / meters, meters)
            acrossDegrees, upDegrees = 0, 0
        end
        return
    end
    local spin = -UP * acrossDegrees + right * -upDegrees
    local degrees = vector.magnitude(spin)
    if degrees >= SMALLEST_SEND then
        send("drag", spin / degrees, degrees)
        acrossDegrees, upDegrees = 0, 0
    end
end

local function stopDrag()
    if lastPointer then
        sendDrag()
        send("dragEnd", UP)
        Input.captureMouse()
        lastPointer = nil
    end
end

local function followPointer()
    local last = lastPointer
    if not last then
        return
    end
    local now = UI.mouse()
    acrossDegrees += (now.x - last.x) * DEGREES_PER_PIXEL
    upDegrees += (now.y - last.y) * DEGREES_PER_PIXEL
    lastPointer = now
end

-- ============================================================
-- 3. The mark
-- ============================================================
-- A line from where the bone joins the one above it to each bone
-- that hangs from it, or a small cross for a bone at the end.

local function drawMark(bone: EntityBone)
    local ragdoll = bone.entity
    local hasBelow = false
    for _, other in ragdoll.bones do
        local parent = other.parent
        if parent and parent.name == bone.name then
            Lines.draw(bone.position, other.position, MARK_LINE)
            hasBelow = true
        end
    end
    if not hasBelow then
        for _, axis in { vector.create(1, 0, 0), UP, vector.create(0, 0, 1) } do
            local reach = axis * MARK_SIZE
            Lines.draw(bone.position - reach, bone.position + reach, CROSS_LINE)
        end
    end
end

-- ============================================================
-- 4. Hooking it up
-- ============================================================
-- `isActive` comes from client/tools.luau: true while the tool gun
-- is out with Pose picked.

-- On a controller the turns are the D-pad, and the rolls are the
-- D-pad's up and down with LB held (modules/pad.luau).
type Nudge = { name: string, key: KeyName, label: string, button: ControllerButton?, layer: Pad.Slot? }

local NUDGES: { Nudge } = {
    { name = "forward", key = "Up", label = "turn forward", button = "DpadUp" },
    { name = "back", key = "Down", label = "turn back", button = "DpadDown" },
    { name = "left", key = "Left", label = "turn left", button = "DpadLeft" },
    { name = "right", key = "Right", label = "turn right", button = "DpadRight" },
    { name = "up", key = "PageUp", label = "roll one way", layer = "up" },
    { name = "down", key = "PageDown", label = "roll the other way", layer = "down" },
}

local function start(isActive: () -> boolean)
    local function isHolding(): boolean
        return isActive() and pickedRagdoll() ~= nil
    end
    -- A press waits while LB is held: then the D-pad is its second set.
    local function whenHolding(act: () -> ())
        return function()
            if isHolding() and not Pad.isLayering() then
                act()
            end
        end
    end
    -- An action with a key, and on a controller either a button of its
    -- own or a place on the D-pad's second set.
    local function hook(name: string, key: KeyName, label: string, pad: ControllerButton | Pad.Slot | nil, act: () -> ())
        local button = if pad and Pad.BUTTONS[pad :: any] == nil then pad :: ControllerButton else nil
        poseAction(name, key, label, button).pressed:connect(whenHolding(act))
        if pad and Pad.BUTTONS[pad :: any] then
            Pad.layered(`pose_{name}`, pad :: Pad.Slot, isHolding, act)
        end
    end
    for _, nudge in NUDGES do
        hook(nudge.name, nudge.key, nudge.label, nudge.button or nudge.layer, function()
            onNudge(nudge.name)
        end)
    end
    hook("freeze", "End", "freeze or free the bone", "right", function()
        if reaching:isDown() then
            send("scale", UP, -1)
        else
            send(if moving:isDown() then "freezeBody" else "freeze", UP)
        end
    end)
    hook("mirror", "M", "mirror the pose", "RightStick", function()
        send("mirror", UP)
    end)
    hook("reset", "Home", "back to the model's own pose", "left", function()
        send(if reaching:isDown() then "scale" else "reset", UP, 1)
    end)
    dragging.pressed:connect(whenHolding(startDrag))
    dragging.released:connect(stopDrag)
    local function everyFrame()
        local bone = pickedBone()
        if not (bone and isActive()) then
            stopDrag()
            return
        end
        followPointer()
        drawMark(bone)
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
    local function everyTick(deltaSeconds: number)
        secondsSinceSend += deltaSeconds
        if lastPointer and secondsSinceSend >= SEND_EVERY_SECONDS - ROUNDING_SECONDS then
            secondsSinceSend = 0
            sendDrag()
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.FixedUpdate:connect(everyTick)
    end)
end

return table.freeze({ start = start })
